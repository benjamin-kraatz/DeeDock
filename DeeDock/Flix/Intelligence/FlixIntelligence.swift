import Foundation
import Observation

/// The background intelligence Flix Pick ranks with: threads, the sensitive guard's verdicts, and
/// what was picked in each app's pickers. Inert by default.
///
/// With ``providers`` empty (previews, tests), every slot keeps its empty value and Flix Pick ranks
/// by recency and kind alone. `installSmartProviders(lookout:)` installs the live providers.
///
/// Task ownership: one coalesced background pass at a time (``historyChanged(items:)``); starting
/// it again cancels the old one. ``stop()`` cancels it. Main actor only.
@MainActor @Observable
final class FlixIntelligence {
    /// The live providers. Assigning replaces them all and clears slots whose provider went away.
    var providers = FlixIntelligenceProviders() {
        didSet { clearMissingSlots() }
    }
    /// The Flix settings the slots obey (`groupsThreads`, `writesCaptions`, …). With `isEnabled` off
    /// nothing runs: the pass is cancelled and no new one starts.
    var settings = FlixSettings() {
        didSet {
            guard settings != oldValue else { return }
            if !settings.isEnabled { stop() }
        }
    }
    /// Settings' "What powers it" rows, kept current by `FlixEngineMonitor`.
    var engines = FlixEngineStatus()

    private(set) var threads: [FlixThread] = []
    /// The sensitive guard's verdicts by item, written through ``reviseAnnotation(for:_:)``.
    private(set) var annotations: [FlixItem.ID: FlixItemAnnotation] = [:]

    @ObservationIgnored private var backgroundTask: Task<Void, Never>?

    init() {}

    // MARK: Background passes

    /// The history changed. Refreshes the analysis cache and threads in the background, coalesced.
    /// Does nothing while the master switch is off.
    func historyChanged(items: [FlixItem]) {
        guard settings.isEnabled, providers.analysis != nil || providers.threads != nil else { return }
        backgroundTask?.cancel()
        let analysis = providers.analysis
        let threads = settings.groupsThreads ? providers.threads : nil
        backgroundTask = Task { [weak self] in
            // Coalesces bursts, such as a Spotlight gather, into one pass.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, self?.settings.isEnabled == true else { return }
            if let analysis {
                await analysis.refresh(items)
                guard !Task.isCancelled else { return }
            }
            if let threads {
                let groups = await threads.threads(for: items)
                guard let self, !Task.isCancelled else { return }
                self.threads = groups
            }
        }
    }

    /// Changes one item's annotation in place, creating it when missing. The sensitive guard writes
    /// its verdicts through here as they arrive, outside the coalesced pass.
    func reviseAnnotation(for id: FlixItem.ID, _ change: (inout FlixItemAnnotation) -> Void) {
        var annotation = annotations[id] ?? FlixItemAnnotation()
        let before = annotation
        change(&annotation)
        guard annotation != before else { return }
        annotations[id] = annotation
    }

    // MARK: Flix Pick

    /// What was picked in `app`'s pickers (a bundle identifier). Empty while learning is off.
    func pickerPicks(for app: String) -> [String: FlixPickMemory.Entry] {
        guard settings.learnsDragDestinations else { return [:] }
        return providers.dragMemory?.pickerPicks(for: app) ?? [:]
    }

    /// Counts a pick in `app`'s picker. Nothing is recorded while learning is off.
    func recordPickerPick(_ path: String, isFolder: Bool, app: String) {
        guard settings.learnsDragDestinations else { return }
        providers.dragMemory?.recordPickerPick(path, isFolder: isFolder, app: app)
    }

    func forgetPickerPick(_ path: String, app: String) { providers.dragMemory?.forgetPickerPick(path, app: app) }

    /// Drops on `app` by kind that Flix Files' panel taught drag memory, for Flix Pick's ranking.
    /// Nothing adds to them any more. Empty while learning is off.
    func dropCounts(for app: String) -> [String: Int] {
        guard settings.learnsDragDestinations else { return [:] }
        return providers.dragMemory?.dropCounts(for: app) ?? [:]
    }

    /// Settings' **Forget**: empties what was picked (and what drops taught).
    func forgetDragMemory() {
        providers.dragMemory?.forget()
        Analytics.track(.flixDragMemoryForgotten(learningOn: settings.learnsDragDestinations))
    }

    // MARK: Teardown

    func stop() {
        backgroundTask?.cancel()
        backgroundTask = nil
    }

    /// Whether a coalesced analysis and Threads pass was scheduled and not cancelled since (it
    /// stays set once it finished). For tests of the master switch.
    var isBackgroundPassPending: Bool { backgroundTask != nil }

    private func clearMissingSlots() {
        if providers.threads == nil { threads = [] }
    }
}
