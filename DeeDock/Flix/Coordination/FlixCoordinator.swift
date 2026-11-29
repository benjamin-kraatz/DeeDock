import AppKit
import Observation

/// Flix Pick's owner, held by `DockCoordinator` for the app's lifetime.
///
/// It owns the recent-files history Flix Pick ranks from, the settings, the background
/// intelligence (threads, the sensitive guard, the analysis cache, pick memory), the sources that
/// feed the history, and Flix Pick itself (``pick``). `DockCoordinator` supplies the one thing only
/// it knows through a closure: how to route the next Settings window to the Flix Pick page.
///
/// Lifecycle: ``start()`` loads the history and applies the settings; every settings change
/// re-applies only what changed; ``stop()`` stops every source and observer and writes the
/// history. Background sources never read a protected folder that was not allowed (see
/// `FlixReadPolicy`), so nothing here can make macOS ask for access on its own.
///
/// The master switch (`FlixSettings.isEnabled`) gates everything that runs in the background:
/// while it is off no source, observer, or provider pass starts, including at launch, and turning
/// it off cancels what is running (``suspendBackgroundWork()``). Settings shows that switch as part
/// of **Flix Pick** (see `FlixSettingsStore.pickIsOn`), so someone who switched Flix Files off
/// keeps Pick and its sources off until they turn Pick on. The history stays on disk.
@MainActor @Observable
final class FlixCoordinator {
    let settingsStore: FlixSettingsStore
    let history: FlixHistory
    let intelligence = FlixIntelligence()
    private(set) var readPolicy = FlixReadPolicy(allowedRoots: [])
    /// A watched folder is being asked for right now.
    private(set) var requestingAccess: String?

    // MARK: Hooks from DockCoordinator
    /// Routes the next Settings window to the Flix Pick page.
    @ObservationIgnored var prepareSettings: (() -> Void)?
    /// Stops the providers' own background work and flushes their caches; whoever installs
    /// providers appends here (see `installSmartProviders(lookout:)`). Run by ``stop()``.
    @ObservationIgnored var stopProviders: [() -> Void] = []
    /// Cancels the providers' running work without tearing them down, for when the master switch
    /// goes off. Their next pass starts it again once it is back on.
    @ObservationIgnored var pauseProviders: [() -> Void] = []

    @ObservationIgnored private let spotlight = FlixSpotlightSource()
    @ObservationIgnored private let watcher = FlixFolderWatcher()
    @ObservationIgnored private var started = false
    @ObservationIgnored private var watchedRoots: [String] = []
    /// The read policy the watcher was started with; it re-checks every event path against it.
    @ObservationIgnored private var watchedPolicy = FlixReadPolicy(allowedRoots: [])
    @ObservationIgnored private var lookoutFolders: () -> [String]
    /// The sensitive file guard: Flix Pick never suggests a file it flags. Set by ``live()``; nil in
    /// previews and tests.
    @ObservationIgnored var sensitive: FlixSensitiveGuard?
    /// Flix Pick beside other apps' Open and Save pickers. Set by ``live()``; nil in previews and
    /// tests, so they never observe another app.
    @ObservationIgnored var pick: FlixPickCoordinator?

    /// - Parameters:
    ///   - lookoutFolders: Folders Lookout's setup read with permission; DOKK may read them too.
    init(settings: FlixSettingsStore, history: FlixHistory,
         lookoutFolders: @escaping () -> [String] = { [] }) {
        settingsStore = settings
        self.history = history
        self.lookoutFolders = lookoutFolders
    }

    /// The live coordinator, reading DOKK's own defaults and Application Support.
    static func live() -> FlixCoordinator {
        let coordinator = FlixCoordinator(settings: FlixSettingsStore(repository: FlixSettingsRepository(defaults: .standard)),
                                          history: FlixHistory.live()) {
            let lookout = LookoutSettingsRepository(defaults: .standard).loadOrDefault()
            return lookout.setupCompleted ? lookout.folders : []
        }
        coordinator.sensitive = FlixSensitiveGuard(folder: FlixStorageLocation.folder())
        coordinator.pick = FlixPickCoordinator()
        return coordinator
    }

    var settings: FlixSettings { settingsStore.settings }

    // MARK: Lifecycle

    func start() {
        guard !started else { return }
        started = true
        history.didChange = { [weak self] in self?.historyDidChange() }
        history.load()
        settingsStore.changed = { [weak self] old, new in self?.apply(new, previous: old) }
        spotlight.deliver = { [weak self] events in self?.receive(events) }
        sensitive?.verdictChanged = { [weak self] id, kind in
            self?.intelligence.reviseAnnotation(for: id) { annotation in
                annotation.isSensitive = kind != nil
                annotation.sensitiveReason = kind?.reason
            }
        }
        pick?.start(with: self)
        apply(settings, previous: nil)
    }

    func stop() {
        guard started else { return }
        started = false
        spotlight.stop()
        watcher.stop()
        sensitive?.stop()
        pick?.stop()
        intelligence.stop()
        for stopProvider in stopProviders { stopProvider() }
        history.didChange = nil
        settingsStore.changed = nil
        history.flush()
    }

    /// Re-applies what changed between two settings values.
    private func apply(_ new: FlixSettings, previous old: FlixSettings?) {
        let enabled = new.isEnabled
        if !enabled, old?.isEnabled != false { suspendBackgroundWork() }
        intelligence.settings = new
        readPolicy = FlixReadPolicy(settings: new, lookoutFolders: lookoutFolders())
        if enabled {
            // Localized names of home folders now readable, off the main actor (FlixFolderNames).
            let policy = readPolicy
            Task { await FlixFolderNames.warm(policy: policy) }
        }
        sensitive?.setEnabled(enabled && new.guardsSensitiveFiles)
        pick?.apply(new)
        if enabled, new.tracksOpenedFiles { spotlight.start(includingFolders: new.tracksFolders) } else { spotlight.stop() }
        restartWatcher()
        historyDidChange()
    }

    /// The master switch went off: cancels every pass and worker that runs on its own. Sources,
    /// the guard, and Flix Pick stop through ``apply(_:previous:)``; providers' caches stay for later.
    private func suspendBackgroundWork() {
        intelligence.stop()
        for pause in pauseProviders { pause() }
    }

    private func restartWatcher() {
        // Spelling only here; the watcher resolves each root on its own queue (`FlixFolderWatcher.start`).
        let roots = settings.isEnabled && settings.tracksWatchedFolders
            ? settings.enabledWatchedFolders.map(\.path).filter(readPolicy.spellingIsReadable) : []
        guard roots != watchedRoots || readPolicy != watchedPolicy else { return }
        watchedRoots = roots
        watchedPolicy = readPolicy
        watcher.start(folders: roots, policy: readPolicy) { [weak self] events in self?.receive(events) }
    }

    // MARK: Sources

    /// Merges events, dropping what the settings do not track, before anything reaches the history.
    ///
    /// Flix Pick suggests files and folders only, so app events are dropped.
    private func receive(_ events: [FlixActivityEvent]) {
        let settings = settings
        // A source stopped by the master switch may still deliver its last batch.
        guard settings.isEnabled else { return }
        let kept = events.filter { event in
            if event.kind == .app { return false }
            if event.kind == .folder, !settings.tracksFolders { return false }
            return true
        }
        guard !kept.isEmpty else { return }
        countRecorded(kept)
        history.record(kept)
    }

    /// `usage_summary` counts of what the sources recorded, and how much of it is noise.
    private func countRecorded(_ events: [FlixActivityEvent]) {
        for event in events {
            switch event.activity {
            case .opened: Analytics.count(.itemsOpened)
            case .downloaded: Analytics.count(.itemsDownloaded)
            case .created: Analytics.count(.itemsNew)
            case .saved, .kept: Analytics.count(.itemsSaved)
            case .link: break
            }
        }
        if settings.hidesNoise {
            Analytics.count(.noiseFiltered, by: events.count { FlixNoiseRules.isNoise(path: $0.path) })
        }
    }

    private func historyDidChange() {
        // No analysis or guard pass while the master switch is off.
        guard settings.isEnabled else { return }
        intelligence.historyChanged(items: history.items)
        sensitive?.update(items: history.items, policy: readPolicy)
    }

    // MARK: Folder access

    /// Asks macOS for a watched folder. Only ever called from a button the person pressed.
    func requestAccess(_ path: String) {
        guard requestingAccess == nil else { return }
        requestingAccess = path
        Task { [weak self] in
            let access = await FlixReadPolicy.requestAccess(path)
            Analytics.track(.flixFolderAccess(access == .allowed ? .granted : .denied, folder: AnalyticsFlixFolder(path: path)))
            guard let self else { return }
            requestingAccess = nil
            settingsStore.setAccess(access, for: path)
        }
    }

    /// Adds a folder chosen in an open panel and asks for it right away, since choosing it was the
    /// explicit request.
    func addWatchedFolder(_ url: URL) {
        let path = FlixPaths.standardized(url.path)
        let policy = FlixReadPolicy(allowedRoots: [])
        settingsStore.addWatchedFolder(path, access: policy.isProtected(path) ? .unknown : .allowed)
        if policy.isProtected(path) { requestAccess(path) }
    }
}
