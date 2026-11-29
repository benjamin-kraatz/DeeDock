import Foundation
import Observation

/// DOKK's own record of recent files, in memory, that Flix Pick ranks from.
///
/// Sources call ``record(_:)``; Flix Pick and the background intelligence read ``items``. Every
/// change schedules a debounced write through ``FlixJSONFile`` off the main actor, so recording
/// never waits for the disk. Main actor only. A history built without a folder (previews, tests)
/// keeps everything in memory and never touches the disk.
///
/// `library.json` beside `history.json` held Flix Files' Favorites and Smart Filters. Flix Files
/// was removed and nothing reads that file any more; it is left on disk untouched.
@MainActor @Observable
final class FlixHistory {
    private(set) var document: FlixHistoryDocument
    /// Set when the saved file could not be read. It was moved aside (see ``FlixJSONFile/quarantine()``)
    /// and the history started over, so a broken file never stops Flix Pick from working.
    private(set) var recoveredFromUnreadableFile = false

    @ObservationIgnored private let historyFile: FlixJSONFile<FlixHistoryDocument>?
    /// Called after every change, so the background intelligence can refresh.
    @ObservationIgnored var didChange: (() -> Void)?

    /// Newest first.
    var items: [FlixItem] { document.items }

    /// - Parameter folder: Where `history.json` lives. Nil keeps everything in memory, for
    ///   previews and tests.
    init(folder: URL?, document: FlixHistoryDocument = FlixHistoryDocument()) {
        historyFile = folder.map { FlixJSONFile(url: $0.appending(path: "history.json")) }
        self.document = document
    }

    /// The live history in DOKK's Application Support folder.
    static func live() -> FlixHistory {
        FlixHistory(folder: FlixStorageLocation.folder())
    }

    /// Reads the saved file. Call once at start-up; it reads synchronously because the file is
    /// small (a few hundred kilobytes at the 5,000-item cap).
    func load() {
        do {
            if let saved = try historyFile?.load() { document = saved }
        } catch {
            historyFile?.quarantine()
            recoveredFromUnreadableFile = true
        }
        didChange?()
    }

    /// Writes pending changes now, for quit.
    func flush() {
        historyFile?.flush()
    }

    // MARK: - Items

    /// Merges what a source saw. See ``FlixHistoryDocument/record(_:)`` for the rules.
    func record(_ event: FlixActivityEvent) {
        guard document.record(event) else { return }
        saveHistory()
    }

    /// Merges a batch with one sort, one capacity pass, and one save: Spotlight's gather and
    /// updates, and the folder watcher's coalesced batches (``FlixHistoryDocument/record(batch:)``).
    func record(_ events: [FlixActivityEvent]) {
        guard document.record(batch: events) else { return }
        saveHistory()
    }

    func item(_ id: FlixItem.ID) -> FlixItem? { document.items.first { $0.id == id } }

    /// Forgets every item. Sources cannot bring back anything dated before now
    /// (``FlixHistoryDocument/clearedAt``).
    func clear(at date: Date = .now) {
        document = .cleared(at: date)
        saveHistory()
    }

    // MARK: - Persistence

    private func saveHistory() {
        historyFile?.schedule(document)
        didChange?()
    }
}
