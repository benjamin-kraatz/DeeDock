import AppKit
import ApplicationServices
import Carbon
import Observation
import SwiftUI

/// Opens and closes the Lookout panel (DEE-174): a general search over clips and files from any app, on the shortcut
/// chosen in Settings (⌥⇧⌘L by default) or from the menu bar menu.
///
/// One exists for the app's lifetime (`HubCoordinator` makes it beside the Lookout engine and Clipboard). `start()`
/// registers the shortcut when Settings allows it; turning the switch off releases it. The panel never activates
/// DOKK: the app in front stays in front, and "Paste in …" pastes there.
///
/// It closes on Escape, a click outside, focus moving to another window, or after an action that leaves (paste,
/// open, reveal). It stays open while the app picker of its opt-in sheet is up.
///
/// Ownership: the shortcut lives from `start()` to `stop()`, and so does the window, made a few seconds after `start()`
/// (`prewarmTask`) so the first open doesn't wait for it; the controller's monitors and the workspace observer
/// for the accessibility display options exist only while the panel is open. A paste waiting to send ⌘V
/// (`pendingPaste`) owns its timer task and an app-activation observer; it ends when it sends, when another app comes
/// to the front, when the panel opens again, or at `stop()`.
@MainActor @Observable
final class LookoutPanelCoordinator: LookoutPanelHost {
    let model: LookoutPanelModel
    /// Whether DOKK holds the chosen shortcut. False while another app holds it and the shortcut is on; Settings says
    /// so.
    private(set) var shortcutAvailable = true

    /// The app that was in front before, when DOKK is (Settings open, say): the app to paste into.
    @ObservationIgnored var previousApplication: () -> NSRunningApplication? = { nil }
    /// Runs before the panel opens, so the dock can close its popovers and the Hub.
    @ObservationIgnored var willOpen: () -> Void = {}
    /// Opens Lookout's onboarding (in the Hub).
    @ObservationIgnored var presentLookoutSetup: () -> Void = {}

    @ObservationIgnored private let shortcut = LookoutPanelShortcut()
    @ObservationIgnored private var controller: LookoutPanelController?
    @ObservationIgnored private var targetApplication: NSRunningApplication?
    @ObservationIgnored private var holds = 0
    @ObservationIgnored private var displayOptionsObserver: NSObjectProtocol?
    @ObservationIgnored private var isRunning = false
    /// Bumped each time the panel opens (`LookoutPanelHost.session`).
    @ObservationIgnored private(set) var session = 0
    /// The panel is open in `session`; false from the moment it starts closing.
    @ObservationIgnored private var sessionIsOpen = false
    @ObservationIgnored private var pendingPaste: PendingPaste?
    /// Makes the window and lays out its views a little after launch, so the first open doesn't pay for them.
    @ObservationIgnored private var prewarmTask: Task<Void, Never>?
    /// How long after `start()` the panel's window is made: after launch work, well before anyone opens it.
    private static let prewarmDelay: Duration = .seconds(3)

    /// A ⌘V on its way: who it's for and what it must find, checked right before sending.
    private struct PendingPaste {
        let session: Int
        /// The app the panel opened over.
        let pid: pid_t
        /// The pasteboard's change count after DOKK's write.
        let changeCount: Int
        let task: Task<Void, Never>
        /// Cancels the paste when an app other than `pid` comes to the front meanwhile.
        let activationObserver: NSObjectProtocol
    }

    var isOpen: Bool { controller?.isVisible ?? false }

    init(clipboard: LookoutClipboard, engine: LookoutEngine) {
        model = LookoutPanelModel(clipboard: clipboard, engine: engine)
        model.host = self
        clipboard.panelShortcutChanged = { [weak self] in self?.configureShortcut() }
    }

    // MARK: Lifecycle

    /// Registers the chosen shortcut when Settings allows it. Does nothing under the test host and in previews.
    func start() {
        guard !HostEnvironment.isTestHost, !HostEnvironment.isPreview else { return }
        isRunning = true
        configureShortcut()
        prewarmTask = Task { [weak self] in
            try? await Task.sleep(for: Self.prewarmDelay)
            guard !Task.isCancelled, let self, isRunning, controller == nil else { return }
            makeController().prewarm()
        }
    }

    /// Closes the panel, releases the shortcut and removes the window.
    func stop() {
        isRunning = false
        prewarmTask?.cancel()
        prewarmTask = nil
        cancelPendingPaste()
        close(animated: false)
        shortcut.stop()
        controller?.stop()
        controller = nil
        model.clipboard.panelShortcutChanged = nil
    }

    /// Holds the chosen combination, or releases it when the shortcut is off. A different choice releases the old
    /// combination before registering the new one (`start` stops first). Picking Off and then a combination again
    /// retries one another app held.
    func configureShortcut() {
        guard isRunning else { return }
        let settings = model.clipboard.settings
        if settings.panelShortcutEnabled {
            guard shortcut.registeredPreset != settings.panelShortcut else { return }
            shortcutAvailable = shortcut.start(settings.panelShortcut) { [weak self] in self?.toggle(source: .hotkey) }
        } else {
            shortcut.stop()
            shortcutAvailable = true
        }
    }

    // MARK: Opening and closing

    func toggle(source: AnalyticsLookoutPanelSource) {
        if isOpen { close() } else { open(source: source) }
    }

    func open(source: AnalyticsLookoutPanelSource) {
        guard !isOpen else { return }
        willOpen()
        // A paste from the last session that hasn't fired yet never fires into this one.
        cancelPendingPaste()
        session += 1
        sessionIsOpen = true
        model.perf.sessionWillOpen(source: source.rawValue, firstOpen: controller == nil)
        let controller = controller ?? makeController()
        let own = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication
        targetApplication = front?.processIdentifier == own ? previousApplication() : front
        readDisplayOptions()
        observeDisplayOptions()
        model.panelWillOpen(frontAppName: targetApplication?.localizedName)
        controller.show()
        if let view = controller.contentView { model.perf.sessionDidShow(in: view, model: model) }
        let clipboard: AnalyticsLookoutPanelClipboard = switch model.clipboardState {
        case .off: .off
        case .on: .on
        case .paused: .paused
        }
        Analytics.track(.lookoutPanelOpened(source: source, clipboard: clipboard))
    }

    func close(animated: Bool = true) {
        guard let controller, controller.isVisible else { return }
        sessionIsOpen = false
        model.perf.note("close")
        holds = 0
        controller.setLowered(false)
        stopObservingDisplayOptions()
        controller.close(animated: animated) { [weak self] in
            // Before the model clears the query, so clearing it isn't measured as a change.
            self?.model.perf.sessionDidEnd()
            self?.model.panelDidClose()
        }
    }

    private func makeController() -> LookoutPanelController {
        let controller = LookoutPanelController(model: model, content: LookoutPanelView(model: model))
        controller.keyDown = { [weak self] in self?.handleKeyDown($0) ?? false }
        controller.outsideClick = { [weak self] _ in
            guard let self, holds == 0 else { return }
            close()
        }
        controller.resignedKey = { [weak self] in self?.handleResignKey() }
        self.controller = controller
        return controller
    }

    // MARK: Events

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let context = model.keyContext(fieldHasSelection: controller?.fieldHasSelection ?? false,
                                       fieldIsComposing: controller?.fieldIsComposing ?? false)
        guard let command = LookoutPanelKeyRouter.command(keyCode: event.keyCode, modifiers: event.modifierFlags,
                                                          context: context) else { return false }
        if !model.perform(command), command == .pasteAnswer { NSSound.beep() }
        return true
    }

    /// Another window took the keyboard (the person switched apps, or clicked a window that takes focus): the panel
    /// closes, unless it holds open for the app picker. Checked on the next turn, after AppKit settled who is key.
    private func handleResignKey() {
        guard holds == 0 else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, holds == 0, let controller, controller.isVisible, !controller.isKey else { return }
            close()
        }
    }

    // MARK: LookoutPanelHost

    func closePanel() { close() }

    var canPaste: Bool { AXIsProcessTrusted() }

    /// The panel closes; then the app it opened over gets the keyboard back and ⌘V. DOKK never activated for the
    /// panel, so usually that app is still active and only the panel's key status passes back to it; when DOKK was in
    /// front (its Settings, say), the remembered app is activated first and ⌘V waits a moment for it.
    ///
    /// The write happened asynchronously, so the session may have ended meanwhile (a click outside, Escape): then
    /// nothing is pasted. During the wait, ⌘V is cancelled if another app comes to the front, and checked once more
    /// right before sending (`sendPendingPaste`).
    func isOpen(in session: Int) -> Bool { session == self.session && sessionIsOpen }

    func closeAndPaste(session: Int, changeCount: Int) {
        guard isOpen(in: session) else { return }
        let target = targetApplication
        close()
        guard let target, !target.isTerminated else { return }
        cancelPendingPaste()
        let needsActivation = !target.isActive
        if needsActivation { target.activate(options: []) }
        let delay: Duration = needsActivation ? .milliseconds(220) : .milliseconds(60)
        let pid = target.processIdentifier
        let observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                if app?.processIdentifier != pid { self?.cancelPendingPaste() }
            }
        }
        let task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.sendPendingPaste(session: session)
        }
        pendingPaste = PendingPaste(session: session, pid: pid, changeCount: changeCount, task: task,
                                    activationObserver: observer)
    }

    /// Sends ⌘V when the pending paste is still this session's, the app it's for is in front, and the pasteboard
    /// still holds DOKK's write (nothing else copied meanwhile). Ends the pending paste either way.
    private func sendPendingPaste(session: Int) {
        guard let pending = pendingPaste, pending.session == session, self.session == session else { return }
        cancelPendingPaste()
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pending.pid,
              model.clipboard.pasteboard?.changeCount == pending.changeCount else { return }
        Self.postCommandV(to: pending.pid)
    }

    private func cancelPendingPaste() {
        guard let pendingPaste else { return }
        pendingPaste.task.cancel()
        NSWorkspace.shared.notificationCenter.removeObserver(pendingPaste.activationObserver)
        self.pendingPaste = nil
    }

    func holdOpen(_ hold: Bool) {
        holds = max(0, holds + (hold ? 1 : -1))
        controller?.setLowered(holds > 0)
    }

    func setUpLookout() {
        close()
        presentLookoutSetup()
    }

    /// ⌘V, down and up, to `pid`, as `RobiAppActions.paste` sends it.
    private static func postCommandV(to pid: pid_t) {
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            event?.flags = .maskCommand
            event?.postToPid(pid)
        }
    }

    // MARK: Display options

    /// Reduce Motion and Reduce Transparency, read from the workspace when the panel opens and when they change
    /// while it's open.
    private func readDisplayOptions() {
        let workspace = NSWorkspace.shared
        model.reduceMotion = workspace.accessibilityDisplayShouldReduceMotion
        model.reduceTransparency = workspace.accessibilityDisplayShouldReduceTransparency
    }

    private func observeDisplayOptions() {
        stopObservingDisplayOptions()
        displayOptionsObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.readDisplayOptions() }
        }
    }

    private func stopObservingDisplayOptions() {
        if let displayOptionsObserver { NSWorkspace.shared.notificationCenter.removeObserver(displayOptionsObserver) }
        displayOptionsObserver = nil
    }
}
