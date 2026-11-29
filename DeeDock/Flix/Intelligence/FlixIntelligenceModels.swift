import Foundation

// The values the providers hand to `FlixIntelligence`. Plain data: nothing here knows which engine
// produced it.

/// A group of related recent activity. Flix Pick suggests a thread's other files beside a picker
/// once one of its members was used in that app.
nonisolated struct FlixThread: Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var emoji: String
    /// One or two sentences about the thread, when Apple Intelligence wrote them.
    var summary: String?
    var memberIDs: [FlixItem.ID]
    /// Apple Intelligence named it; false: its folder did.
    var namedByAppleIntelligence = false
}

/// What the sensitive guard knows about one item. Flix Pick never suggests a sensitive item.
nonisolated struct FlixItemAnnotation: Equatable, Sendable {
    /// The item shows an ID, bank details, or a key.
    var isSensitive = false
    var sensitiveReason: String?

    init(isSensitive: Bool = false, sensitiveReason: String? = nil) {
        self.isSensitive = isSensitive
        self.sensitiveReason = sensitiveReason
    }
}

/// How each engine is doing, for Settings' "What powers it" rows. `FlixEngineMonitor` keeps
/// `FlixIntelligence.engines` current.
nonisolated struct FlixEngineStatus: Equatable, Sendable {
    nonisolated enum State: Equatable, Sendable {
        /// Not supported on this Mac.
        case unavailable
        case off
        /// Ready; `detail` is an optional count such as folders.
        case ready(detail: Int?)
        case needsSetup
    }
    var lookout: State = .unavailable
    var appleIntelligence: State = .unavailable
}
