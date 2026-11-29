import AppKit
import ApplicationServices

/// Flix Pick: when another app shows an Open picker, a slim rail beside it lists the files that app
/// most likely wants. A click selects the row in the picker, ⌥-click, double-click, and ⌃1–⌃5 also
/// press its default button, and a drag drops it in. The panel never takes focus from the app
/// (DEE-164, `docs/mockups/flix-pick.html`). Save pickers are left alone (DEE-169).
///
/// Owned by `FlixCoordinator` (``FlixCoordinator/pick``, set by `live()`), which calls
/// ``start(with:)``, ``apply(_:)`` on every settings change, and ``stop()``. It runs only while
/// **Flix Pick** is on, and stays silent without Accessibility permission, which it never asks
/// for. Apps in **Not in <App>** and DOKK itself are never observed.
///
/// Per picker: `FlixPickObserver` reports it (``FlixPickEvent``); the suggestions are built from
/// Flix's data (`FlixPickCandidates`) after the app's document types are read off the main actor;
/// files that are gone are dropped where the read policy lets DOKK look. The rail shows only when
/// a suggestion is confident (``FlixPickSignals/isConfident``); otherwise the picker is still
/// followed, so its pick is learned and measured. A global mouse-down monitor (location and click
/// count only) runs while the picker is open, so its closing can be told apart
/// (`FlixPickClosing`); what was picked is learned into drag memory
/// (`FlixIntelligence.recordPickerPick`) and, as ranks and a category only, reported with where it
/// stood in the suggestions. While the rail shows, ``FlixPickHotkeys`` reads ⌃1–⌃5. The panel
/// hides when the picker closes or loses focus, its app moves to the back, the displays change, or
/// the Mac sleeps.
///
/// Task ownership: at most one rows task (``rowsTask``) and one action (``actionTask``) at a time;
/// a new picker or a closed one cancels both. Main actor.
@MainActor
final class FlixPickCoordinator {
    private weak var flix: FlixCoordinator?
    private let observer = FlixPickObserver()
    private let hotkeys = FlixPickHotkeys()
    let state = FlixPickState()
    private var panel: FlixPickPanelController?
    private var isActive = false

    /// The picker Flix Pick is following now.
    private struct Session {
        var picker: FlixPickPicker
        var bundleIdentifier: String
        var category: FlixAppCategory
        var evidence: FlixPickClosingEvidence
        /// The panel showed for this picker, so its closing is reported.
        var shown = false
        /// Reported once per picker: the rail opened, and the picker had nothing likely.
        var expanded = false
        var reportedNoCandidates = false
        /// The rows shown, by standardized path, for the chosen row's rank when it closes.
        var rowPaths: [String] = []
        /// The best candidates whether shown or not (``FlixPickSuggestions/ranked``), for where the
        /// chosen file stood when the rail stayed hidden or did not list it.
        var rankedPaths: [String] = []
    }

    private var session: Session?
    /// A picker that closed while an action that may press its default button was still running.
    /// Its closing is resolved when that action reports whether the press went through, so a
    /// rejected press (Save with an empty name) is never learned as a pick.
    private var closingDuringConfirm: (session: Session, at: Date, pressedAt: Date?)?
    /// A picker that lost focus without closing, kept so it is recognized when focus returns.
    private var parked: Session?
    /// The action running on a row; a double-click on it upgrades it to a confirm.
    private struct Action {
        let row: FlixPickRow
        let rank: Int
        let kind: FlixPickPickerKind
        var trigger: FlixPickTrigger
        var confirm: Bool
        let started: ContinuousClock.Instant
        /// The route of the click a double-click completes, which already moved the picker.
        var earlierRoute: AnalyticsFlixPickRoute?
    }

    private var running: Action?
    /// A finished click's report, held for the double-click interval so a double-click reports once.
    private var heldReport: (action: Action, result: FlixPickActionResult, task: Task<Void, Never>)?
    private var rowsTask: Task<Void, Never>?
    private var actionTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var messageTask: Task<Void, Never>?
    private var types: [String: (open: FlixPickDocumentTypes, save: FlixPickDocumentTypes)] = [:]
    private var mouseMonitor: Any?
    private var systemObservers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var hovering = false
    private var menuOpen = false
    private var dragging = false

    init() {}

    // MARK: Lifecycle

    func start(with flix: FlixCoordinator) {
        self.flix = flix
        observer.event = { [weak self] event in self?.handle(event) }
        state.activate = { [weak self] row, trigger, confirm in self?.activate(row, trigger: trigger, confirm: confirm) }
        state.beginDrag = { [weak self] row, view, event in self?.beginDrag(row, view: view, event: event) }
        state.hoverChanged = { [weak self] inside in self?.hoverChanged(inside) }
        state.disableForApp = { [weak self] in self?.disableForCurrentApp() }
        state.prepareSettings = { [weak self] in
            if let kind = self?.session?.picker.kind {
                Analytics.track(.flixPickSettingsOpened(picker: AnalyticsFlixPickerKind(kind)))
            }
            self?.flix?.prepareSettings?()
            self?.hide()
        }
        state.menuTracking = { [weak self] open in
            self?.menuOpen = open
            if !open { self?.scheduleCollapse() }
        }
        hotkeys.pressed = { [weak self] index in self?.pressedHotkey(index) ?? false }
    }

    /// Starts or stops with the settings: Flix Files and Flix Pick on.
    func apply(_ settings: FlixSettings) {
        observer.excluded = Set(settings.flixPickExcludedApps)
        let active = settings.isEnabled && settings.showsFlixPick
        guard active != isActive else { return }
        isActive = active
        if active {
            observer.start()
            observeSystem()
        } else {
            deactivate()
        }
    }

    func stop() {
        deactivate()
        panel?.stop()
        panel = nil
        observer.event = nil
        hotkeys.pressed = nil
    }

    private func deactivate() {
        isActive = false
        observer.stop()
        endSession()
        parked = nil
        closingDuringConfirm = nil
        for entry in systemObservers { entry.center.removeObserver(entry.token) }
        systemObservers = []
        heldReport?.task.cancel()
        heldReport = nil
    }

    /// Displays changing and the Mac going to sleep hide the panel.
    private func observeSystem() {
        guard systemObservers.isEmpty else { return }
        let hide: @Sendable (Notification) -> Void = { [weak self] _ in MainActor.assumeIsolated { self?.hide() } }
        systemObservers.append((NotificationCenter.default, NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main, using: hide)))
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            systemObservers.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main, using: hide)))
        }
    }

    // MARK: Picker events

    private func handle(_ event: FlixPickEvent) {
        guard isActive else { return }
        switch event {
        case .appeared(let picker, let returning):
            appeared(picker, returning: returning)
        case .changed(let picker):
            guard session?.picker.serial == picker.serial else { return }
            session?.picker = picker
            state.buttonTitle = picker.buttonTitle
            panel?.follow(Self.appKit(picker.frame))
        case .selection(let serial, let url):
            guard session?.picker.serial == serial else { return }
            session?.evidence.selection = url
        case .closed(let serial, let destroyed, let pressedAt):
            guard session?.picker.serial == serial else { return }
            closed(destroyed: destroyed, pressedAt: pressedAt)
        }
    }

    private func appeared(_ picker: FlixPickPicker, returning: Bool) {
        guard let flix, AXIsProcessTrusted(),
              let app = NSRunningApplication(processIdentifier: picker.processIdentifier),
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let bundleIdentifier = app.bundleIdentifier,
              !flix.settings.flixPickExcludedApps.contains(bundleIdentifier) else { return }
        endSession()
        if returning, var restored = parked, restored.picker.serial == picker.serial {
            restored.picker = picker
            session = restored
        } else {
            session = Session(picker: picker, bundleIdentifier: bundleIdentifier,
                              category: FlixAppCategory.of(bundleIdentifier: bundleIdentifier, bundleURL: app.bundleURL),
                              evidence: FlixPickClosingEvidence())
        }
        parked = nil
        installMouseMonitor()
        let appName = app.localizedName ?? bundleIdentifier
        let bundleURL = app.bundleURL
        let serial = picker.serial
        rowsTask = Task { [weak self] in
            guard let self else { return }
            let types = await documentTypes(bundleIdentifier, bundleURL: bundleURL)
            guard !Task.isCancelled, session?.picker.serial == serial, let flix = self.flix else { return }
            let suggestions = FlixPickCandidates.suggestions(
                for: context(appName: appName, bundleIdentifier: bundleIdentifier, types: types.open, flix: flix),
                limit: FlixPickRanker.limit * 2)
            let missing = await Self.missing(suggestions.rows.map(\.path), policy: flix.readPolicy)
            guard !Task.isCancelled, session?.picker.serial == serial else { return }
            for path in missing { flix.intelligence.forgetPickerPick(path, app: bundleIdentifier) }
            let rows = Array(suggestions.rows.filter { !missing.contains($0.path) }.prefix(FlixPickRanker.limit))
            session?.rankedPaths = suggestions.ranked
            show(rows, appName: appName)
        }
    }

    private func context(appName: String, bundleIdentifier: String, types: FlixPickDocumentTypes,
                         flix: FlixCoordinator) -> FlixPickContext {
        let intelligence = flix.intelligence
        let settings = flix.settings
        let sensitive = settings.guardsSensitiveFiles
            ? Set(intelligence.annotations.filter { $0.value.isSensitive }.keys) : []
        let guardian = settings.guardsSensitiveFiles ? flix.sensitive : nil
        var context = FlixPickContext(appName: appName, types: types, items: flix.history.items,
                                      picks: intelligence.pickerPicks(for: bundleIdentifier),
                                      dropCounts: intelligence.dropCounts(for: bundleIdentifier),
                                      threads: settings.groupsThreads ? intelligence.threads : [],
                                      sensitive: sensitive, hidesNoise: settings.hidesNoise, now: .now)
        if let guardian { context.isSensitivePath = { guardian.verdict(forPath: $0) != nil } }
        return context
    }

    private func show(_ rows: [FlixPickRow], appName: String) {
        guard var current = session, let flix else { return }
        // Nothing confident: no panel, but the picker is still followed so a pick there is learned
        // and measured against the candidates that were held back.
        guard !rows.isEmpty else {
            if !current.shown, !current.reportedNoCandidates {
                session?.reportedNoCandidates = true
                Analytics.track(.flixPickNoCandidates(picker: AnalyticsFlixPickerKind(current.picker.kind),
                                                      appCategory: current.category,
                                                      reason: current.rankedPaths.isEmpty ? .noCandidates : .notConfident))
            }
            return
        }
        state.refreshAccessibilityOptions()
        state.kind = current.picker.kind
        state.appName = appName
        state.buttonTitle = current.picker.buttonTitle
        state.rows = rows
        state.now = .now
        state.policy = flix.readPolicy
        state.message = nil
        state.busyRowID = nil
        let panel = panel ?? makePanel()
        panel.show(beside: Self.appKit(current.picker.frame))
        hotkeys.start()
        current.rowPaths = rows.map { FlixPaths.standardized($0.path) }
        if !current.shown {
            current.shown = true
            Analytics.track(.flixPickShown(picker: AnalyticsFlixPickerKind(current.picker.kind),
                                           appCategory: current.category, candidateCount: rows.count))
        }
        session = current
    }

    private func makePanel() -> FlixPickPanelController {
        let controller = FlixPickPanelController(state: state, content: FlixPickView(state: state))
        panel = controller
        return controller
    }

    /// The picker closed (`destroyed`) or only lost focus. `pressedAt` is set when its destruction
    /// proves Flix Pick's own press closed it (see `FlixPickEvent.closed`).
    private func closed(destroyed: Bool, pressedAt: Date?) {
        guard let current = session else { return }
        rowsTask?.cancel()
        actionTask?.cancel()
        panel?.hide()
        hotkeys.stop()
        removeMouseMonitor()
        session = nil
        guard destroyed else {
            parked = current
            return
        }
        parked = nil
        // The action that pressed may not have reported its press yet, even though the task was
        // just cancelled: it always finishes, and resolves this closing then.
        if running?.confirm == true {
            closingDuringConfirm = (current, .now, pressedAt)
            return
        }
        var closing = current
        Self.credit(&closing.evidence, pressedAt: pressedAt)
        resolveClosing(closing, at: .now)
    }

    /// Flix Pick's own press counts as the pick only when the picker's destruction proved that
    /// very press closed it.
    private static func credit(_ evidence: inout FlixPickClosingEvidence, pressedAt: Date?) {
        guard let pressedAt, let pressed = evidence.flixPressed, pressed.at == pressedAt else { return }
        evidence.confirmedByFlix = pressed
    }

    /// Decides how the picker closed, learns the pick, and reports it with where the chosen file
    /// stood in the suggestions, whether the rail showed or not (DEE-169). Only ranks and a
    /// category leave the Mac, never the file.
    private func resolveClosing(_ current: Session, at date: Date) {
        let (outcome, chosen) = FlixPickClosing.outcome(current.evidence, closedAt: date)
        if let chosen, outcome == .pickedViaFlixPick || outcome == .pickedElsewhere {
            flix?.intelligence.recordPickerPick(chosen, isFolder: false, app: current.bundleIdentifier)
        }
        let standing = FlixPickStanding(chosen: chosen, rows: current.rowPaths, ranked: current.rankedPaths,
                                        isInHistory: { [weak flix] path in
                                            flix?.history.items.contains { $0.path.map(FlixPaths.standardized) == path } ?? false
                                        })
        Analytics.track(.flixPickPickerClosed(AnalyticsFlixPickClosing(
            picker: AnalyticsFlixPickerKind(current.picker.kind), outcome: outcome, shown: current.shown,
            chosenRank: standing.rowRank, candidateRank: standing.candidateRank, chosenSource: standing.source)))
    }

    private func endSession() {
        rowsTask?.cancel()
        rowsTask = nil
        actionTask?.cancel()
        actionTask = nil
        running = nil
        state.busyRowID = nil
        removeMouseMonitor()
        hide()
        session = nil
    }

    private func hide() {
        collapseTask?.cancel()
        hovering = false
        hotkeys.stop()
        panel?.hide()
    }

    // MARK: Mouse presses on the picker

    /// Where the person presses the mouse while the picker is open: only the location, matched
    /// against the picker's own buttons and list, and the click count. Keys are never watched.
    private func installMouseMonitor() {
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            let clicks = event.clickCount
            let point = NSEvent.mouseLocation
            MainActor.assumeIsolated { self?.pressed(at: point, clickCount: clicks) }
        }
    }

    private func removeMouseMonitor() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
    }

    private func pressed(at point: CGPoint, clickCount: Int) {
        guard let picker = session?.picker else { return }
        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? 0
        // AppKit (bottom-left, y up) to Accessibility (top-left, y down): only y flips.
        let target = picker.target(at: CGPoint(x: point.x, y: primaryMaxY - point.y))
        session?.evidence.lastPress = (target, clickCount, .now)
    }

    // MARK: Keys

    /// ⌃1–⌃5 from ``FlixPickHotkeys``: the row at `index` is put into the picker and opened, like an
    /// ⌥-click. False when the rail is not on screen, has no such row, or the picker's app is no
    /// longer in front, so the key passes on. The last check matters right after an app switch:
    /// the session ends only once the Accessibility thread detaches, and until then a ⌃-digit is
    /// meant for the new app.
    private func pressedHotkey(_ index: Int) -> Bool {
        guard let current = session, current.shown, panel?.isVisible == true, state.rows.indices.contains(index),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == current.picker.processIdentifier
        else { return false }
        activate(state.rows[index], trigger: .keyboard, confirm: true)
        return true
    }

    // MARK: Rows

    private func activate(_ row: FlixPickRow, trigger: FlixPickTrigger, confirm: Bool) {
        guard let current = session, panel?.isVisible == true else { return }
        if var action = running {
            // The second click of a double-click while the first click's jump still runs.
            guard action.row.id == row.id, confirm, !action.confirm else { return }
            action.confirm = true
            action.trigger = trigger
            running = action
            return
        }
        var started = ContinuousClock.now
        var trigger = trigger
        var earlierRoute: AnalyticsFlixPickRoute?
        if let held = heldReport {
            held.task.cancel()
            heldReport = nil
            if held.action.row.id == row.id, trigger == .doubleClick {
                // Reported once, as the double-click it became.
                started = held.action.started
                earlierRoute = held.result.route
            } else {
                report(held.action, held.result)
            }
        }
        if trigger == .doubleClick, !confirm { trigger = .click }
        let rank = (state.rows.firstIndex { $0.id == row.id } ?? 0) + 1
        let action = Action(row: row, rank: rank, kind: current.picker.kind, trigger: trigger, confirm: confirm,
                            started: started, earlierRoute: earlierRoute)
        running = action
        state.busyRowID = row.id
        setMessage(nil)
        let picker = current.picker
        actionTask = Task { [weak self] in
            guard let self else { return }
            var result = await FlixPickRouter.perform(path: row.path, picker: picker, confirm: confirm,
                                                      observer: observer)
            // A double-click arrived while the click's jump ran: press the default button now.
            if !confirm, running?.confirm == true, result.selected, !Task.isCancelled {
                let second = await FlixPickRouter.perform(path: row.path, picker: picker, confirm: true,
                                                          observer: observer)
                // The whole confirmation, including when the press went through.
                result = FlixPickActionResult(route: result.route, selected: true, confirmed: second.confirmed,
                                              failure: second.failure, confirmedAt: second.confirmedAt)
            }
            finish(running ?? action, result: result, serial: picker.serial)
        }
    }

    private func finish(_ action: Action, result: FlixPickActionResult, serial: Int) {
        if running?.row.id == action.row.id { running = nil }
        actionTask = nil
        if state.busyRowID == action.row.id { state.busyRowID = nil }
        let path = FlixPaths.standardized(action.row.path)
        // A press that went through, at the time the Accessibility thread took right after it. It
        // becomes the pick only when the picker's destruction proves it closed it (`credit`).
        let pressed = result.confirmed ? result.confirmedAt.map { (path: path, at: $0) } : nil
        if let pressed { session?.evidence.flixPressed = pressed }
        if var closing = closingDuringConfirm, closing.session.picker.serial == serial {
            closingDuringConfirm = nil
            if let pressed { closing.session.evidence.flixPressed = pressed }
            Self.credit(&closing.session.evidence, pressedAt: closing.pressedAt)
            resolveClosing(closing.session, at: closing.at)
        }
        if session?.picker.serial == serial {
            if result.selected {
                session?.evidence.placedByFlix = path
                // Setting the selection through Accessibility may not post a selection change.
                session?.evidence.selection = URL(fileURLWithPath: path)
            }
            if !result.selected, let failure = result.failure, failure != .pickerClosed {
                setMessage(String(localized: failure == .secureInput ? .flixPickFailedSecureInput : .flixPickFailed))
            }
        }
        // A plain click waits out the double-click interval, so a double-click reports once.
        if action.trigger == .click, !result.confirmed, result.selected {
            let task = Task { [weak self] in
                try? await Task.sleep(for: .seconds(NSEvent.doubleClickInterval))
                guard !Task.isCancelled, let self, let held = heldReport else { return }
                heldReport = nil
                report(held.action, held.result)
            }
            heldReport = (action, result, task)
        } else {
            report(action, result)
        }
        scheduleCollapse()
    }

    private func report(_ action: Action, _ result: FlixPickActionResult) {
        let duration = Int((ContinuousClock.now - action.started) / .milliseconds(1))
        let route = result.route == .alreadyThere ? action.earlierRoute ?? result.route : result.route
        Analytics.track(.flixPickUsed(AnalyticsFlixPickUse(
            picker: AnalyticsFlixPickerKind(action.kind), rank: action.rank, trigger: AnalyticsFlixPickTrigger(action.trigger),
            route: route, confirmed: result.confirmed, result: result.selected ? .selected : .failed,
            failure: result.failure, durationMs: max(0, duration))))
    }

    private func setMessage(_ message: String?) {
        messageTask?.cancel()
        state.message = message
        guard message != nil else { return }
        messageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self else { return }
            state.message = nil
            scheduleCollapse()
        }
    }

    // MARK: Dragging a row in

    private func beginDrag(_ row: FlixPickRow, view: NSView, event: NSEvent) {
        guard let current = session, let flix else { return }
        let started = ContinuousClock.now
        let rank = (state.rows.firstIndex { $0.id == row.id } ?? 0) + 1
        let icon = FlixIconProvider.icon(for: row.item, policy: flix.readPolicy)
        dragging = FlixDragSession.begin(items: [row.item], icons: [row.item.id: icon], from: view, event: event,
                                         moved: { _ in },
                                         ended: { [weak self] accepted, point in
                                             self?.dragEnded(row, rank: rank, kind: current.picker.kind,
                                                             serial: current.picker.serial, accepted: accepted,
                                                             at: point, started: started)
                                         })
        state.draggingRowID = dragging ? row.id : nil
    }

    private func dragEnded(_ row: FlixPickRow, rank: Int, kind: FlixPickPickerKind, serial: Int, accepted: Bool,
                           at point: CGPoint, started: ContinuousClock.Instant) {
        dragging = false
        state.draggingRowID = nil
        scheduleCollapse()
        guard accepted, let picker = session?.picker, picker.serial == serial,
              Self.appKit(picker.frame).contains(point) else { return }
        session?.evidence.placedByFlix = FlixPaths.standardized(row.path)
        let action = Action(row: row, rank: rank, kind: kind, trigger: .drag, confirm: false, started: started)
        report(action, FlixPickActionResult(route: .drag, selected: true))
    }

    // MARK: Hover and the menu

    private func hoverChanged(_ inside: Bool) {
        hovering = inside
        if inside {
            collapseTask?.cancel()
            panel?.setOpen(true)
            if var current = session, current.shown, !current.expanded {
                current.expanded = true
                session = current
                Analytics.track(.flixPickExpanded(picker: AnalyticsFlixPickerKind(current.picker.kind),
                                                  candidateCount: current.rowPaths.count))
            }
        } else {
            scheduleCollapse()
        }
    }

    /// Closes the rail shortly after the pointer left, unless the menu, a drag, an action, or a
    /// note keeps it open.
    private func scheduleCollapse() {
        collapseTask?.cancel()
        guard !hovering else { return }
        collapseTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(280))
            guard !Task.isCancelled, let self, !hovering, !menuOpen, !dragging, running == nil,
                  state.message == nil else { return }
            panel?.setOpen(false)
        }
    }

    private func disableForCurrentApp() {
        guard let current = session, let store = flix?.settingsStore else { return }
        Analytics.track(.flixPickDisabledForApp(appCategory: current.category))
        hide()
        if !store.settings.flixPickExcludedApps.contains(current.bundleIdentifier) {
            store.settings.flixPickExcludedApps.append(current.bundleIdentifier)
        }
    }

    // MARK: Helpers

    /// The app's declared types, read once per app and launch, off the main actor.
    private func documentTypes(_ bundleIdentifier: String, bundleURL: URL?)
        async -> (open: FlixPickDocumentTypes, save: FlixPickDocumentTypes) {
        if let known = types[bundleIdentifier] { return known }
        guard let bundleURL else { return (.anything, .anything) }
        let loaded = await Self.loadTypes(bundleURL)
        types[bundleIdentifier] = loaded
        return loaded
    }

    @concurrent nonisolated private static func loadTypes(_ url: URL)
        async -> (open: FlixPickDocumentTypes, save: FlixPickDocumentTypes) {
        FlixPickDocumentTypes.load(bundleURL: url)
    }

    /// The paths among `paths` that are gone. Only paths the read policy lets DOKK look at are
    /// checked, so no Files and Folders prompt can appear; the rest are kept. Off the main actor.
    @concurrent nonisolated private static func missing(_ paths: [String], policy: FlixReadPolicy) async -> Set<String> {
        var missing = Set<String>()
        for path in paths {
            guard let resolved = policy.resolve(path) else { continue }
            if !FileManager.default.fileExists(atPath: resolved) { missing.insert(path) }
        }
        return missing
    }

    /// An Accessibility frame in AppKit's screen space (see `FlixPickPlacement.appKitRect`).
    private static func appKit(_ rect: CGRect) -> CGRect {
        FlixPickPlacement.appKitRect(fromAX: rect, primaryMaxY: NSScreen.screens.first?.frame.maxY ?? 0)
    }
}
