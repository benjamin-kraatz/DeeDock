import AppKit
import ApplicationServices
import Carbon
import Observation
import SwiftUI

/// Opens and closes the Lookout panel (DEE-174): a general search over clips and files from any app, on ⌥Space.
///
/// One exists for the app's lifetime (`HubCoordinator` makes it beside the Lookout engine and Clipboard). `start()`
/// registers the shortcut when Settings allows it; turning the switch off releases it. The panel never activates
/// DOKK: the app in front stays in front, and "Paste in …" pastes there.
///
/// It closes on Escape, a click outside, focus moving to another window, or after an action that leaves (paste,
/// open, reveal). It stays open while the app picker of its opt-in sheet is up.
///
/// Ownership: the shortcut lives from `start()` to `stop()`; the controller's monitors and the workspace observer
/// for the accessibility display options exist only while the panel is open.
@MainActor @Observable
final class LookoutPanelCoordinator: LookoutPanelHost {
    let model: LookoutPanelModel
    /// Whether DOKK holds ⌥Space. False while another app holds it and the switch is on; Settings says so.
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

    var isOpen: Bool { controller?.isVisible ?? false }

    init(clipboard: LookoutClipboard, engine: LookoutEngine) {
        model = LookoutPanelModel(clipboard: clipboard, engine: engine)
        model.host = self
        clipboard.panelShortcutChanged = { [weak self] _ in self?.configureShortcut() }
    }

    // MARK: Lifecycle

    /// Registers ⌥Space when Settings allows it. Does nothing under the test host and in previews.
    func start() {
        guard !HostEnvironment.isTestHost, !HostEnvironment.isPreview else { return }
        isRunning = true
        configureShortcut()
    }

    /// Closes the panel, releases ⌥Space and removes the window.
    func stop() {
        isRunning = false
        close(animated: false)
        shortcut.stop()
        controller?.stop()
        controller = nil
        model.clipboard.panelShortcutChanged = nil
    }

    /// Holds or releases ⌥Space as the switch says. Enabling again retries a combination another app held.
    func configureShortcut() {
        guard isRunning else { return }
        if model.clipboard.settings.panelShortcutEnabled {
            guard !shortcut.isRegistered else { return }
            shortcutAvailable = shortcut.start { [weak self] in self?.toggle(source: .hotkey) }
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
        let controller = controller ?? makeController()
        let own = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication
        targetApplication = front?.processIdentifier == own ? previousApplication() : front
        readDisplayOptions()
        observeDisplayOptions()
        model.panelWillOpen(frontAppName: targetApplication?.localizedName)
        controller.show()
        let clipboard: AnalyticsLookoutPanelClipboard = switch model.clipboardState {
        case .off: .off
        case .on: .on
        case .paused: .paused
        }
        Analytics.track(.lookoutPanelOpened(source: source, clipboard: clipboard))
    }

    func close(animated: Bool = true) {
        guard let controller, controller.isVisible else { return }
        holds = 0
        controller.setLowered(false)
        stopObservingDisplayOptions()
        controller.close(animated: animated) { [weak self] in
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
        let context = model.keyContext(fieldHasSelection: controller?.fieldHasSelection ?? false)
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
    func closeAndPaste() {
        let target = targetApplication
        close()
        guard let target, !target.isTerminated else { return }
        let needsActivation = !target.isActive
        if needsActivation { target.activate(options: []) }
        let delay: Duration = needsActivation ? .milliseconds(220) : .milliseconds(60)
        let pid = target.processIdentifier
        Task {
            try? await Task.sleep(for: delay)
            Self.postCommandV(to: pid)
        }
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
