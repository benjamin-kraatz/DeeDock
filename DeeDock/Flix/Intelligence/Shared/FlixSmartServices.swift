import Foundation

/// What the background providers share: Lookout through ``semantic``, the file analysis cache, and
/// narrow views of Flix's settings, history, and read policy.
///
/// One per `FlixCoordinator`, made by `installSmartProviders(lookout:)`. Providers hold it; it
/// holds Flix's objects without owning them. ``stop()`` flushes the cache and cancels nothing
/// itself: each provider cancels its own work in its `stop()`. Main actor.
@MainActor
final class FlixSmartServices {
    let semantic: FlixSemanticIndex
    let analyses: FlixAnalysisStore
    /// Flix's Application Support folder, or nil in tests and previews (caches stay in memory).
    let storage: URL?

    private let settingsStore: FlixSettingsStore
    private let history: FlixHistory
    private let intelligence: FlixIntelligence
    private let policy: () -> FlixReadPolicy

    init(lookout: LookoutEngine?, settingsStore: FlixSettingsStore, history: FlixHistory, intelligence: FlixIntelligence,
         storage: URL?, policy: @escaping () -> FlixReadPolicy) {
        semantic = FlixSemanticIndex(lookout: lookout)
        analyses = FlixAnalysisStore(folder: storage)
        self.storage = storage
        self.settingsStore = settingsStore
        self.history = history
        self.intelligence = intelligence
        self.policy = policy
    }

    /// The live storage folder, or nil under the test host and in previews.
    static var liveStorage: URL? {
        HostEnvironment.isTestHost || HostEnvironment.isPreview ? nil : FlixStorageLocation.folder()
    }

    var settings: FlixSettings { settingsStore.settings }
    var readPolicy: FlixReadPolicy { policy() }
    var items: [FlixItem] { history.items }
    func item(_ id: FlixItem.ID) -> FlixItem? { history.item(id) }

    func load() { analyses.load() }

    func stop() { analyses.flush() }

    /// Asks for a fresh analysis and Threads pass, which `FlixIntelligence` coalesces for two
    /// seconds. Background work calls this after it cached new results, so the next pass picks
    /// them up.
    func requestRefresh() {
        intelligence.historyChanged(items: history.items)
    }
}
