import Foundation

/// Keeps the analysis cache (`FlixAnalysisStore`) current: a caption for files with cryptic names
/// and the kind of documents a person reads, which thread names (`FlixThreadNamer`) and the
/// sensitive guard use.
///
/// Each history pass (`FlixIntelligence.historyChanged`, coalesced to one every two seconds) is
/// quick: it stamps the newest files and queues the ones without a current analysis. Reading files
/// and asking Apple Intelligence happen in this provider's own worker, one file at a time, newest
/// first, at most ``queueLimit`` waiting. It caches each result by path and stamp, and asks for a
/// new pass after every few files, which then lets threads and the guard use them.
///
/// Respects the settings on every pass: nothing at all while the master switch is off, and no
/// reading without `writesCaptions`. Reads only what `FlixReadPolicy` allows, so it never makes
/// macOS ask for a folder. ``stop()`` cancels the worker. Main actor.
@MainActor
final class FlixAnalysisProvider: FlixAnalysisProviding {
    /// The newest items considered for reading and stamps each pass.
    static let consideredItems = 400
    /// The most files waiting to be read.
    static let queueLimit = 40
    /// A model call that failed is tried again after this long.
    static let retryAfter: TimeInterval = 86_400

    private let services: FlixSmartServices
    private var queue: [FlixItem.ID] = []
    private var worker: Task<Void, Never>?
    /// Apple Intelligence read a document at this path: the sensitive guard settles its verdict.
    var documentRead: ((String) -> Void)?

    init(services: FlixSmartServices) {
        self.services = services
    }

    func stop() {
        worker?.cancel()
        worker = nil
        queue = []
    }

    func refresh(_ items: [FlixItem]) async {
        guard services.settings.isEnabled, services.settings.writesCaptions else {
            stop()
            return
        }
        let policy = services.readPolicy
        let files = items.filter { $0.path != nil && $0.kind != .app && $0.kind != .link }
        let recent = Array(files.prefix(Self.consideredItems))
        let readable = recent.compactMap(\.path).filter(policy.canRead)
        let stamps = await FlixContentReader.stamps(readable, policy: policy)
        guard !Task.isCancelled else { return }
        enqueue(recent.filter { item in
            guard let path = item.path, let stamp = stamps[path] else { return false }
            return needsAnalysis(item, record: services.analyses[path], stamp: stamp)
        })
        services.analyses.prune(keeping: Set(items.compactMap(\.path)))
    }

    // MARK: Reading in the background

    private func needsAnalysis(_ item: FlixItem, record: FlixAnalysisRecord?, stamp: FlixFileStamp) -> Bool {
        guard let record, record.stamp == stamp else { return true }
        guard Self.wantsModel(item), FlixLanguageModel.isAvailable else { return false }
        if record.modelFailed { return Date.now.timeIntervalSince(record.analyzedAt) > Self.retryAfter }
        return !record.modelConsidered
    }

    /// Files Apple Intelligence reads: cryptic names (for a caption) and documents a person reads
    /// (for their kind and facts).
    private static func wantsModel(_ item: FlixItem) -> Bool {
        FlixFileNaming.isCryptic(item.name)
            || (item.kind == .document && FlixFactExtractor.readsFacts(contentType: item.contentTypeIdentifier, name: item.name))
    }

    private func enqueue(_ items: [FlixItem]) {
        let waiting = Set(queue)
        // Newest first: what just arrived is what the person looks at.
        queue = (items.map(\.id).filter { !waiting.contains($0) } + queue).prefix(Self.queueLimit).map { $0 }
        guard worker == nil, !queue.isEmpty else { return }
        worker = Task { [weak self] in
            await self?.drain()
            self?.worker = nil
        }
    }

    private func drain() async {
        var unshown = 0
        while !Task.isCancelled, !queue.isEmpty {
            let id = queue.removeFirst()
            guard !Task.isCancelled else { break }
            // Re-checked per file: switching Flix Pick or captions off stops the worker at once.
            guard services.settings.isEnabled else { break }
            // Spelling only on the main actor; `stamps` resolves the path off it and skips what the
            // policy refuses, so an unreadable file is never analyzed.
            guard services.settings.writesCaptions, let item = services.item(id), let path = item.path,
                  services.readPolicy.spellingIsReadable(path),
                  let stamp = await FlixContentReader.stamps([path], policy: services.readPolicy)[path] else { continue }
            guard needsAnalysis(item, record: services.analyses[path], stamp: stamp) else {
                // Read meanwhile (an earlier pass queued it twice): the cached analysis stands.
                Analytics.count(.aiCacheHits)
                continue
            }
            let analyzed = await FlixFileAnalyzer.analyze(item, stamp: stamp, useModel: FlixLanguageModel.isAvailable,
                                                          policy: services.readPolicy)
            guard !Task.isCancelled else { break }
            if analyzed?.caption != nil { Analytics.count(.captionsGenerated) }
            // A file that couldn't be read gets an empty record, so it isn't read again until it changes.
            services.analyses.set(analyzed ?? FlixAnalysisRecord(stamp: stamp, analyzedAt: .now), for: path)
            if analyzed?.documentKind != nil { documentRead?(path) }
            unshown += 1
            if unshown >= 4 {
                services.requestRefresh()
                unshown = 0
            }
        }
        if unshown > 0, !Task.isCancelled { services.requestRefresh() }
    }
}
