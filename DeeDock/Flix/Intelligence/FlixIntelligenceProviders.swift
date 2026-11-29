import Foundation

// The provider protocols `FlixIntelligence` calls. All providers are main-actor objects: they take
// value snapshots, do heavy work off the main actor themselves, and hand values back.

/// Groups recent activity into Threads, which Flix Pick uses to suggest a thread's other files.
@MainActor protocol FlixThreadProviding: AnyObject {
    func threads(for items: [FlixItem]) async -> [FlixThread]
}

/// Keeps the analysis cache current: reads new or changed files in the background (a caption for
/// a cryptic name, a document's kind), which thread names and the sensitive guard use.
@MainActor protocol FlixAnalysisProviding: AnyObject {
    /// Queues what in `items` needs reading. Returns quickly; the reading runs in the provider's
    /// own worker.
    func refresh(_ items: [FlixItem]) async
}

/// What Flix Pick learned on this Mac: picks in other apps' pickers, and the drops Flix Files'
/// panel counted.
@MainActor protocol FlixDragMemoryProviding: AnyObject {
    /// Settings' **Forget**.
    func forget()
    /// The paths picked in `app`'s (a bundle identifier) Open and Save pickers. Empty while
    /// learning is off.
    func pickerPicks(for app: String) -> [String: FlixPickMemory.Entry]
    /// Counts a pick of `path` in `app`'s picker. Ignored while learning is off.
    func recordPickerPick(_ path: String, isFolder: Bool, app: String)
    /// Forgets a picked path that is gone.
    func forgetPickerPick(_ path: String, app: String)
    /// Drops on `destination` by kind (``FlixDragMemory/kindClass(of:)``). Empty while learning is off.
    func dropCounts(for destination: String) -> [String: Int]
}

/// The live providers. Every slot is optional; nil leaves it out.
@MainActor struct FlixIntelligenceProviders {
    var threads: (any FlixThreadProviding)?
    var analysis: (any FlixAnalysisProviding)?
    var dragMemory: (any FlixDragMemoryProviding)?

    init() {}
}
