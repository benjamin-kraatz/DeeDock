import AppKit
import Observation
import os

/// Lookout's Clipboard (DEE-174): keeps what the person copies, on this Mac, so the Lookout panel finds it by meaning
/// and by words next to their files. The composition point of the settings, the capture (`ClipboardWatcher`,
/// `ClipboardCaptureRules`, `ClipboardReader`), the store (`ClipStore`) and the processing (`ClipProcessor`); Settings
/// and the panel read and drive it.
///
/// One exists for the app's lifetime (`HubCoordinator` makes it, beside the Lookout engine whose query encoder it
/// shares). It does nothing until the person turns Clipboard on, and never under the test host or in previews
/// (`live(engine:)` returns an inert one there).
///
/// Turning Clipboard off stops capture and deletes every clip with the store's folder. That deletion is recorded as
/// pending before it starts and cleared only once the folder is gone (`pendingWipe`); while it's pending the store is
/// never opened, and every start (launch, turning on, "Try Again") retries it first. Pausing stops capture only:
/// nothing copied meanwhile is kept, and kept clips stay searchable. Retention is applied at start, every
/// `ClipboardLimits.sweepInterval`, and when the choice changes; pinned clips never expire.
///
/// Main actor. Owned tasks: `lifecycleTask` (opening the store), `wipeTask` (retrying a pending deletion),
/// `captureTask` (the chain that keeps copies in the order they were made), `sweepTask` (the retention timer), and one
/// `purgeTasks` entry per deleted clip still within its undo window. `stop()` and turning off cancel all of them; a store call that arrives after the store closed
/// throws `ClipStore.Failure.closed` and changes nothing.
@MainActor @Observable
final class LookoutClipboard {
    /// Copies skipped without reading their content, since capture started.
    nonisolated struct SkipCounts: Equatable, Sendable {
        /// The app marked the copy as private, temporary or generated (a password manager, say).
        var markedPrivate = 0
        /// The copy looked like a secret (`ClipboardSecretDetector`).
        var secrets = 0
        /// Which app made the copy couldn't be told (`ClipboardWatcher.Change.unclear`), so it wasn't read.
        var unclearSource = 0

        var total: Int { markedPrivate + secrets + unclearSource }
    }

    private(set) var settings: ClipboardSettings
    /// The newest clips, last copied first, at most `ClipboardLimits.recentLimit`.
    var recent: [ClipSummary] = []
    /// How many clips are kept.
    var clipCount = 0
    /// The space the clips take on disk (database and pictures); nil before it's read.
    var storedBytes: Int64?
    var skipped = SkipCounts()
    /// Whether macOS lets DOKK read what's copied; checked at each copy.
    var access: ClipboardPasteboardAccess = .allowed
    /// Bumped whenever clips change (a copy kept, a picture read, a vector stored, a pin, a delete): a search showing
    /// clips should run again.
    var revision = 0
    /// True while a copy is being kept or clips are being read and embedded: the panel's "Adding a clip…".
    var isAddingClip: Bool { isKeeping || isProcessing }
    /// A copy is on its way into the store (`captureTask` runs).
    var isKeeping: Bool { keepingCount > 0 }
    /// How many noticed copies are still on their way into the store.
    var keepingCount = 0
    /// `ClipProcessor` reads pictures or embeds clips.
    private(set) var isProcessing = false
    /// Deleting every clip failed; it's retried at the next start or with "Try Again" (`retryPendingWipe`). Settings
    /// shows it, and the counts aren't reset to zero meanwhile.
    private(set) var wipeFailed = false
    /// Called after the person chose another panel shortcut or turned it off (`setPanelShortcut`): the Lookout panel
    /// releases the old combination and registers the new one.
    @ObservationIgnored var panelShortcutChanged: (() -> Void)?

    /// Where the clips are kept.
    @ObservationIgnored let store: ClipStore
    @ObservationIgnored let processor: ClipProcessor
    @ObservationIgnored let watcher: ClipboardWatcher?
    @ObservationIgnored let pasteboard: NSPasteboard?
    @ObservationIgnored let encoder: () -> (any LookoutQueryEncoding)?
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let repository: ClipboardSettingsRepository?
    @ObservationIgnored private let modelsFolder: URL
    @ObservationIgnored private let canRun: Bool
    /// True between `start()` and `stop()` while Clipboard is on.
    @ObservationIgnored private(set) var isRunning = false
    @ObservationIgnored var lifecycleTask: Task<Void, Never>?
    @ObservationIgnored var captureTask: Task<Void, Never>?
    @ObservationIgnored private var sweepTask: Task<Void, Never>?
    @ObservationIgnored private var wipeTask: Task<Void, Never>?
    /// Deleting every clip started and hasn't finished. Saved as it changes (`ClipboardSettingsRepository`), so it
    /// outlives a failure or a quit; while it's true the store is never opened.
    @ObservationIgnored private var pendingWipe: Bool {
        didSet { repository?.setPendingWipe(pendingWipe) }
    }
    @ObservationIgnored var purgeTasks: [ClipID: Task<Void, Never>] = [:]
    /// A preview's model: its counts are pinned and nothing runs.
    @ObservationIgnored private(set) var isPreview = false

    /// - Parameters:
    ///   - settings: The settings to start with (usually `repository.loadOrDefault()`).
    ///   - repository: Where changes are saved; nil never saves.
    ///   - folder: The store's folder (`LookoutPaths.clipboard`).
    ///   - modelsFolder: Where Lookout's model files are (`LookoutPaths.models`).
    ///   - pasteboard: The pasteboard to watch and write to; nil never captures (previews, tests of the store).
    ///   - encoder: Lookout's query encoder, read at each use; nil when there's none.
    ///   - canRun: False for a model that must never start (previews, the test host).
    ///   - now: The clock; tests pass their own.
    init(settings: ClipboardSettings, repository: ClipboardSettingsRepository?, folder: URL, modelsFolder: URL,
         pasteboard: NSPasteboard?, encoder: @escaping () -> (any LookoutQueryEncoding)?, canRun: Bool,
         now: @escaping () -> Date = Date.init) {
        self.settings = settings
        self.repository = repository
        self.modelsFolder = modelsFolder
        self.pasteboard = pasteboard
        self.encoder = encoder
        self.canRun = canRun
        self.now = now
        pendingWipe = repository?.hasPendingWipe ?? false
        let store = ClipStore(folder: folder)
        self.store = store
        processor = ClipProcessor(store: store, encoder: encoder, modelsFolder: modelsFolder)
        watcher = pasteboard.map { ClipboardWatcher(pasteboard: $0) }
        processor.onChange = { [weak self] in self?.clipsChanged() }
        processor.onWorkingChanged = { [weak self] in self?.isProcessing = $0 }
        watcher?.changed = { [weak self] in self?.pasteboardChanged($0) }
    }

    /// The real one: the general pasteboard, Lookout's data folder, the engine's query encoder, and the settings in
    /// the standard defaults. Inert under the test host and in previews.
    static func live(engine: LookoutEngine) -> LookoutClipboard {
        guard !HostEnvironment.isTestHost, !HostEnvironment.isPreview else { return inert() }
        let repository = ClipboardSettingsRepository(defaults: .standard)
        return LookoutClipboard(settings: repository.loadOrDefault(), repository: repository,
                                folder: engine.paths.clipboard, modelsFolder: engine.paths.models, pasteboard: .general,
                                encoder: { [weak engine] in engine?.queryEncoder }, canRun: true)
    }

    /// One that never runs, never saves and never touches the pasteboard: previews, the test host.
    static func inert(settings: ClipboardSettings = ClipboardSettings()) -> LookoutClipboard {
        let base = FileManager.default.temporaryDirectory.appending(path: "LookoutClipboardInert",
                                                                    directoryHint: .isDirectory)
        return LookoutClipboard(settings: settings, repository: nil, folder: base.appending(path: "Clipboard"),
                                modelsFolder: base.appending(path: "Models"), pasteboard: nil, encoder: { nil },
                                canRun: false)
    }

    // MARK: Lifecycle

    /// Starts Clipboard if it's on: opens the store, removes clips deleted before the last quit and those past
    /// retention, then captures (unless paused) and processes what waits. Does nothing when it can't run or is
    /// already running.
    ///
    /// A deletion of every clip still pending (it failed, or DOKK quit during it) is retried first, whether or not
    /// Clipboard is on, and the store opens only once it succeeded.
    func start() {
        guard canRun, !isRunning, wipeTask == nil else { return }
        if pendingWipe {
            retryPendingWipe()
            return
        }
        guard settings.isEnabled else { return }
        isRunning = true
        let store = store
        lifecycleTask = Task { [weak self] in
            do {
                try await store.open()
                // Undo windows don't survive a quit.
                try await store.purgeDeleted(before: nil)
            } catch {
                LookoutLog.logger.error("Can't open the clip store: \(String(describing: error), privacy: .public)")
                return
            }
            guard !Task.isCancelled, let self else { return }
            lifecycleTask = nil
            updateCapture()
            startSweeping()
            processor.schedule(after: .zero)
            await refresh()
        }
    }

    /// Stops everything: capture, processing, the retention timer, pending purges, and closes the store. Clips stay
    /// on disk; clips within their undo window are removed at the next start.
    func stop() {
        cancelWork()
        guard isRunning else { return }
        isRunning = false
        let store = store
        Task { await store.close() }
    }

    /// Stops capture and cancels every owned task, leaving the store as it is.
    private func cancelWork() {
        wipeTask?.cancel()
        wipeTask = nil
        watcher?.stop()
        processor.stop()
        lifecycleTask?.cancel()
        lifecycleTask = nil
        captureTask?.cancel()
        captureTask = nil
        sweepTask?.cancel()
        sweepTask = nil
        purgeTasks.values.forEach { $0.cancel() }
        purgeTasks = [:]
    }

    /// The model files finished downloading: clips that waited for them are embedded now.
    func modelDidArrive() {
        guard isRunning else { return }
        processor.modelDidArrive()
    }

    /// Frees the loaded vectors (the panel closed); the next meaning search loads them again.
    func releaseMemory() {
        let store = store
        Task { await store.releaseVectors() }
    }

    // MARK: Settings

    /// Turns Clipboard on or off. Turning it off stops capture and deletes every clip and picture.
    func setEnabled(_ enabled: Bool) async {
        guard enabled != settings.isEnabled else { return }
        // Owed from this moment: saved before "off" is, and before any await, so a quit anywhere in between still
        // deletes the clips at the next launch.
        if !enabled { pendingWipe = true }
        var new = settings
        new.isEnabled = enabled
        // A fresh start is never paused.
        if enabled { new.isPaused = false }
        save(new)
        Analytics.track(.clipboardCaptureToggled(enabled: enabled))
        if enabled {
            start()
        } else {
            await removeEverything(keepRunning: false)
        }
    }

    /// Pauses or resumes capture. Kept clips stay searchable; nothing copied while paused is kept, even after
    /// resuming (`ClipboardWatcher.start` starts from the current change count).
    func setPaused(_ paused: Bool) {
        guard paused != settings.isPaused else { return }
        var new = settings
        new.isPaused = paused
        save(new)
        updateCapture()
    }

    func setRetention(_ retention: ClipboardSettings.Retention) {
        guard retention != settings.retention else { return }
        var new = settings
        new.retention = retention
        save(new)
        Task { await sweep() }
    }

    /// Chooses the combination that opens the Lookout panel; nil turns the shortcut off and keeps the last choice.
    func setPanelShortcut(_ preset: LookoutPanelShortcutPreset?) {
        var new = settings
        new.panelShortcutEnabled = preset != nil
        if let preset { new.panelShortcut = preset }
        guard new != settings else { return }
        save(new)
        panelShortcutChanged?()
    }

    /// Switches excluding an app listed under "Don't keep copies from" on or off.
    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        guard let index = settings.excludedApps.firstIndex(where: { $0.bundleID == bundleID }) else { return }
        var new = settings
        new.excludedApps[index].isExcluded = excluded
        save(new)
    }

    /// Adds the app at `url` to "Don't keep copies from", switched on. An app already listed is switched on.
    ///
    /// - Returns: False when `url` isn't an app with a bundle identifier.
    @discardableResult
    func addExcludedApp(at url: URL) -> Bool {
        guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else { return false }
        if settings.excludedApps.contains(where: { $0.bundleID == bundleID }) {
            setExcluded(bundleID, true)
            return true
        }
        let name = (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
        var new = settings
        new.excludedApps.append(.init(bundleID: bundleID, name: name, isExcluded: true))
        save(new)
        return true
    }

    /// Takes an app off the "Don't keep copies from" list.
    func removeExcludedApp(_ bundleID: String) {
        var new = settings
        new.excludedApps.removeAll { $0.bundleID == bundleID }
        guard new != settings else { return }
        save(new)
    }

    private func save(_ new: ClipboardSettings) {
        settings = new
        do {
            try repository?.save(new)
        } catch {
            LookoutLog.logger.error("Can't save Clipboard settings: \(String(describing: error), privacy: .public)")
        }
    }

    /// Runs the watcher exactly while Clipboard runs, is on and isn't paused.
    private func updateCapture() {
        guard let watcher else { return }
        if isRunning, lifecycleTask == nil, settings.isCapturing { watcher.start() } else { watcher.stop() }
    }

    // MARK: Retention

    private func startSweeping() {
        sweepTask?.cancel()
        sweepTask = Task(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                await self?.sweep()
                try? await Task.sleep(for: ClipboardLimits.sweepInterval)
            }
        }
    }

    /// Removes the clips past retention (pinned ones never expire).
    func sweep() async {
        guard isRunning, let cutoff = settings.retention.cutoff(now: now()) else { return }
        do {
            if try await store.removeExpired(before: cutoff) > 0 { clipsChanged() }
        } catch {
            LookoutLog.logger.error("Clipboard retention failed: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: Removing everything

    /// "Delete All Clips": every clip goes, Clipboard stays on.
    func deleteAll() async {
        // Saved before any await, like turning off, so a quit during the deletion retries it at the next launch.
        pendingWipe = true
        await removeEverything(keepRunning: settings.isEnabled)
    }

    /// Stops all work, deletes the store's folder (`wipe` closes the store), and starts again when `keepRunning`. Work
    /// in flight is cancelled and waited for first, so nothing writes into the folder as it's deleted; the store is
    /// closed by the wipe itself rather than by a separate task that could land after the restart's `open()`.
    ///
    /// `pendingWipe` is saved before the folder goes (by the callers, before their first await) and cleared only
    /// after, so a failure or a quit leaves it set: the store stays closed, Settings offers "Try Again", and the next
    /// launch retries.
    private func removeEverything(keepRunning: Bool) async {
        let lifecycle = lifecycleTask, capture = captureTask, wipe = wipeTask
        cancelWork()
        isRunning = false
        await lifecycle?.value
        await capture?.value
        // A retry in flight was cancelled above, so it neither clears `pendingWipe` nor starts Clipboard again.
        await wipe?.value
        // The callers set it before their first await already; set again so this path never deletes without it.
        pendingWipe = true
        let deleted = await deleteFolder()
        skipped = SkipCounts()
        keepingCount = 0
        isProcessing = false
        finishWipe(deleted: deleted)
        if deleted, keepRunning { start() }
    }

    /// "Try Again" in Settings, and every start while a deletion is pending: deletes the folder again, then starts
    /// Clipboard if it's on.
    func retryPendingWipe() {
        guard canRun, pendingWipe, !isRunning, wipeTask == nil else { return }
        wipeTask = Task { [weak self] in
            guard let self else { return }
            let deleted = await deleteFolder()
            // Cancelled: `removeEverything` took over and deletes again itself.
            guard !Task.isCancelled else { return }
            wipeTask = nil
            finishWipe(deleted: deleted)
            if deleted { start() }
        }
    }

    /// Deletes the store's folder. False when it failed (logged).
    private func deleteFolder() async -> Bool {
        do {
            try await store.wipe()
            return true
        } catch {
            LookoutLog.logger.error("Can't delete the clips: \(String(describing: error), privacy: .public)")
            return false
        }
    }

    /// Records how a deletion of every clip ended. Only a finished one clears `pendingWipe` and shows zero clips; a
    /// failed one keeps the counts as they were, since the clips may still be on disk.
    private func finishWipe(deleted: Bool) {
        wipeFailed = !deleted
        // Either way the store is closed now: a panel showing clips searches again (and finds none).
        revision += 1
        guard deleted else { return }
        pendingWipe = false
        recent = []
        clipCount = 0
        storedBytes = nil
    }

    // MARK: Refresh

    /// Something changed the clips: lists and searches refresh.
    func clipsChanged() {
        revision += 1
        Task { await refresh() }
    }

    /// Reads the newest clips, the count and the size on disk again.
    func refresh() async {
        guard isRunning, !isPreview else { return }
        do {
            recent = try await store.recent(limit: ClipboardLimits.recentLimit)
            let storage = try await store.storage()
            clipCount = storage.clips
            storedBytes = storage.bytes
        } catch {
            // Closed meanwhile (turned off): the wipe resets the state.
        }
    }

    // MARK: Previews

    /// A model that never runs, with pinned settings, clips and counts.
    static func preview(settings: ClipboardSettings = ClipboardSettings(), recent: [ClipSummary] = [],
                        clipCount: Int = 0, bytes: Int64? = nil, skipped: SkipCounts = SkipCounts(),
                        access: ClipboardPasteboardAccess = .allowed) -> LookoutClipboard {
        let model = inert(settings: settings)
        model.isPreview = true
        model.recent = recent
        model.clipCount = clipCount
        model.storedBytes = bytes
        model.skipped = skipped
        model.access = access
        return model
    }

    isolated deinit {
        lifecycleTask?.cancel()
        wipeTask?.cancel()
        captureTask?.cancel()
        sweepTask?.cancel()
        purgeTasks.values.forEach { $0.cancel() }
    }
}
