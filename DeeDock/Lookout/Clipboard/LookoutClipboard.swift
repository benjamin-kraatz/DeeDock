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
/// Turning Clipboard off stops capture and deletes every clip with the store's folder. Pausing stops capture only:
/// nothing copied meanwhile is kept, and kept clips stay searchable. Retention is applied at start, every
/// `ClipboardLimits.sweepInterval`, and when the choice changes; pinned clips never expire.
///
/// Main actor. Owned tasks: `lifecycleTask` (opening the store), `captureTask` (the chain that keeps copies in the
/// order they were made), `sweepTask` (the retention timer), and one `purgeTasks` entry per deleted clip still within
/// its undo window. `stop()` and turning off cancel all of them; a store call that arrives after the store closed
/// throws `ClipStore.Failure.closed` and changes nothing.
@MainActor @Observable
final class LookoutClipboard {
    /// Copies skipped without reading their content, since capture started.
    nonisolated struct SkipCounts: Equatable, Sendable {
        /// The app marked the copy as private, temporary or generated (a password manager, say).
        var markedPrivate = 0
        /// The copy looked like a secret (`ClipboardSecretDetector`).
        var secrets = 0

        var total: Int { markedPrivate + secrets }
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
    /// Called after the person switched ⌥Space on or off (`setPanelShortcutEnabled`): the Lookout panel registers or
    /// releases its shortcut.
    @ObservationIgnored var panelShortcutChanged: ((Bool) -> Void)?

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
        let store = ClipStore(folder: folder)
        self.store = store
        processor = ClipProcessor(store: store, encoder: encoder, modelsFolder: modelsFolder)
        watcher = pasteboard.map(ClipboardWatcher.init)
        processor.onChange = { [weak self] in self?.clipsChanged() }
        processor.onWorkingChanged = { [weak self] in self?.isProcessing = $0 }
        watcher?.changed = { [weak self] in self?.pasteboardChanged() }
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
    func start() {
        guard canRun, !isRunning, settings.isEnabled else { return }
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

    func setPanelShortcutEnabled(_ enabled: Bool) {
        guard enabled != settings.panelShortcutEnabled else { return }
        var new = settings
        new.panelShortcutEnabled = enabled
        save(new)
        panelShortcutChanged?(enabled)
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
        await removeEverything(keepRunning: settings.isEnabled)
    }

    /// Stops all work, deletes the store's folder (`wipe` closes the store), and starts again when `keepRunning`. Work
    /// in flight is cancelled and waited for first, so nothing writes into the folder as it's deleted; the store is
    /// closed by the wipe itself rather than by a separate task that could land after the restart's `open()`.
    private func removeEverything(keepRunning: Bool) async {
        let lifecycle = lifecycleTask, capture = captureTask
        cancelWork()
        isRunning = false
        await lifecycle?.value
        await capture?.value
        do {
            try await store.wipe()
        } catch {
            LookoutLog.logger.error("Can't delete the clips: \(String(describing: error), privacy: .public)")
        }
        recent = []
        clipCount = 0
        storedBytes = nil
        skipped = SkipCounts()
        keepingCount = 0
        isProcessing = false
        revision += 1
        if keepRunning { start() }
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
        captureTask?.cancel()
        sweepTask?.cancel()
        purgeTasks.values.forEach { $0.cancel() }
    }
}
