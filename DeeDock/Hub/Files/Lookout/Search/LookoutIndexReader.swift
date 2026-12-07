import Foundation
import os

/// The app's read side of the Lookout index: owns the read-only `IndexStore` and its `Searcher`, off the main actor.
///
/// SQLite's WAL lets this connection read while the index service writes, so a search never waits for indexing. The
/// actor serializes every use of the store and the searcher, which are not thread-safe.
///
/// - The store opens on first use, and again on every later call until the service has created the index: before
///   that `search` returns nil.
/// - Vectors load lazily (the first meaning search, or `prepareVectors`) and leave with `releaseVectors`.
/// - `indexDidChange` reloads loaded vectors at once if the last reload is at least `reloadInterval` old, else once
///   that interval is up (one trailing reload covers any number of changes in between). Released vectors aren't
///   touched: the next load reads them fresh.
actor LookoutIndexReader: LookoutIndexSearching {
    /// The shortest time between two reloads while the service keeps adding vectors.
    nonisolated static let reloadInterval: Duration = .seconds(2)

    private let directory: URL
    private var store: IndexStore?
    private var searcher: Searcher?
    private var lastReload: ContinuousClock.Instant?
    /// The index changed since the vectors were read.
    private var stale = false
    /// The pending trailing reload; cancelled when the vectors are released.
    private var trailingReload: Task<Void, Never>?

    /// - Parameter directory: The folder `index.sqlite` is in (`LookoutPaths.index`).
    init(directory: URL) {
        self.directory = directory
    }

    func search(_ request: LookoutSearchRequest) throws -> LookoutResultSet? {
        guard let searcher = try openIfNeeded() else { return nil }
        let wasLoaded = searcher.vectorsLoaded
        // The index stores real paths (/private/var, not /var), as the crawl reports them.
        let scope = request.scope.map { FolderSelection.realPath(($0 as NSString).standardizingPath) }
        let results = try searcher.search(request.text, queryVector: request.vector, scope: scope,
                                          kinds: request.kinds, filter: request.filter, limit: request.limit,
                                          prefixLast: request.prefixLast)
        if !wasLoaded, searcher.vectorsLoaded { didReload() }
        return results
    }

    func similar(_ request: LookoutSimilarRequest) throws -> LookoutSimilarResults? {
        guard let searcher = try openIfNeeded() else { return nil }
        let wasLoaded = searcher.vectorsLoaded
        let scope = request.scope.map(Self.indexPath)
        let results = try searcher.similar(to: request.vector, queryIsPicture: request.queryIsPicture,
                                           words: request.words, excluding: Set(request.excluding.map(Self.indexPath)), scope: scope,
                                           filter: request.filter, limit: request.limit)
        if !wasLoaded, searcher.vectorsLoaded { didReload() }
        return results
    }

    func similarSource(path: String, segmentID: Int64?) -> LookoutSimilarSource? {
        guard let searcher = try? openIfNeeded() else { return nil }
        do {
            return try searcher.similarSource(path: Self.indexPath(path), preferredSegment: segmentID)
        } catch {
            LookoutLog.logger.error("Can't read a stored Lookout vector: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    func indexedPaths(_ paths: [String]) -> Set<String> {
        guard let searcher = try? openIfNeeded() else { return [] }
        // Asked by the caller's spelling, answered in it: the index stores real paths.
        let byIndexPath = Dictionary(paths.map { (Self.indexPath($0), $0) }, uniquingKeysWith: { first, _ in first })
        let found = (try? searcher.indexedPaths(Set(byIndexPath.keys))) ?? []
        return Set(found.compactMap { byIndexPath[$0] })
    }

    func fileVectors(_ paths: [String]) -> [String: LookoutFileVector] {
        guard let searcher = try? openIfNeeded(), !paths.isEmpty else { return [:] }
        let byIndexPath = Dictionary(paths.map { (Self.indexPath($0), $0) }, uniquingKeysWith: { first, _ in first })
        do {
            let found = try searcher.fileVectors(paths: Set(byIndexPath.keys))
            return Dictionary(found.compactMap { key, value in byIndexPath[key].map { ($0, value) } },
                              uniquingKeysWith: { first, _ in first })
        } catch {
            LookoutLog.logger.error("Can't read stored Lookout vectors: \(String(describing: error), privacy: .public)")
            return [:]
        }
    }

    func passageTexts(segmentIDs: [Int64]) -> [Int64: String] {
        guard let searcher = try? openIfNeeded(), !segmentIDs.isEmpty else { return [:] }
        do {
            return try searcher.passageTexts(segmentIDs: segmentIDs)
        } catch {
            LookoutLog.logger.error("Can't read Lookout passages: \(String(describing: error), privacy: .public)")
            return [:]
        }
    }

    /// A path as the index stores it: standardized and real (/private/var, not /var), as the crawl reports it.
    private static func indexPath(_ path: String) -> String {
        FolderSelection.realPath((path as NSString).standardizingPath)
    }

    func prepareVectors() {
        guard let searcher = try? openIfNeeded(), !searcher.vectorsLoaded else { return }
        do {
            try searcher.reload()
            didReload()
        } catch {
            LookoutLog.logger.error("Can't load Lookout vectors: \(String(describing: error), privacy: .public)")
        }
    }

    func releaseVectors() {
        trailingReload?.cancel()
        trailingReload = nil
        stale = false
        searcher?.releaseVectors()
    }

    func indexDidChange() {
        guard let searcher = try? openIfNeeded(), searcher.vectorsLoaded else { return }
        stale = true
        guard trailingReload == nil else { return }
        let elapsed = lastReload.map { ContinuousClock.now - $0 } ?? Self.reloadInterval
        guard elapsed < Self.reloadInterval else { return reloadIfStale() }
        let wait = Self.reloadInterval - elapsed
        trailingReload = Task { [weak self] in
            try? await Task.sleep(for: wait)
            guard !Task.isCancelled else { return }
            await self?.trailingReloadFired()
        }
    }

    func closeIndex() {
        trailingReload?.cancel()
        trailingReload = nil
        stale = false
        lastReload = nil
        // The last references go, so SQLite closes the file; `openIfNeeded` opens whatever is there next time.
        searcher = nil
        store = nil
    }

    func searchableFileCounts(under folders: [String]) -> [String: Int] {
        guard (try? openIfNeeded()) != nil, let store else { return [:] }
        var counts: [String: Int] = [:]
        for folder in folders {
            // The index stores real paths (/private/var, not /var).
            let real = FolderSelection.realPath((folder as NSString).standardizingPath)
            if let count = try? store.searchableFileCount(under: real) { counts[folder] = count }
        }
        return counts
    }

    private func trailingReloadFired() {
        trailingReload = nil
        reloadIfStale()
    }

    private func reloadIfStale() {
        guard stale, let searcher, searcher.vectorsLoaded else { return }
        do {
            try searcher.reload()
            didReload()
        } catch {
            LookoutLog.logger.error("Can't reload Lookout vectors: \(String(describing: error), privacy: .public)")
        }
    }

    private func didReload() {
        lastReload = .now
        stale = false
    }

    /// The searcher, opening the index read-only first if it's there now.
    private func openIfNeeded() throws -> Searcher? {
        if let searcher { return searcher }
        guard let store = try IndexStore.openReadOnly(directory: directory) else { return nil }
        let searcher = try Searcher(store: store, loadVectors: false)
        self.store = store
        self.searcher = searcher
        return searcher
    }
}
