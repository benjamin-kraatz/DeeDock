import AppKit
import SwiftUI

/// Owns the Lookout panel's window: where it goes, its open and close animation, and the event monitors that exist
/// only while it's on screen.
///
/// ## Monitors
/// A local key-down monitor offers every key in the panel to ``keyDown`` before the search field sees it (arrows,
/// Return, ⌘ shortcuts, Tab, Escape). Mouse-down monitors close the panel on a click outside it: a local one for
/// DOKK's other windows (the dock) and the panel's transparent shadow margin, a global one for other apps. All three
/// are installed by `show` and removed by `close`; nothing polls.
///
/// ## Focus
/// The window is a non-activating panel: `show` makes it key without activating DOKK, so the app in front keeps its
/// menu bar and stays the app "Paste in …" pastes into.
@MainActor
final class LookoutPanelController {
    private let window = LookoutPanelWindow()
    private let model: LookoutPanelModel
    private var keyMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?
    /// Bumped by every show and close, so a stale close animation never orders out a panel shown again.
    private var generation = 0
    /// The glass's frame in screen coordinates while shown.
    private var panelFrame: CGRect = .zero

    /// True from `show` until the close animation has finished.
    private(set) var isVisible = false
    /// A key-down in the panel. Returning true consumes it.
    var keyDown: ((NSEvent) -> Bool)?
    /// A mouse-down outside the glass: in another app (nil), in another DOKK window, or on the shadow margin.
    var outsideClick: ((NSEvent?) -> Void)?
    /// The panel stopped being key.
    var resignedKey: (() -> Void)?

    init<Content: View>(model: LookoutPanelModel, content: Content) {
        self.model = model
        let hosting = LookoutPanelHostingView(rootView: content)
        hosting.sizingOptions = []
        hosting.safeAreaRegions = []
        window.contentView = hosting
        window.resignedKey = { [weak self] in self?.resignedKey?() }
    }

    var isKey: Bool { window.isKeyWindow }

    /// The hosting view, for the display link that times the panel's frames (`LookoutPanelPerf`).
    var contentView: NSView? { window.contentView }

    /// Lays out the panel's views once while the window is off screen, so SwiftUI has built them before the first
    /// `show` and opening only updates them.
    func prewarm() {
        guard !isVisible else { return }
        window.contentView?.layoutSubtreeIfNeeded()
    }

    /// The search field's text is partly selected, so ⌘C copies it rather than the row.
    var fieldHasSelection: Bool {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else { return false }
        return editor.selectedRange().length > 0
    }

    /// An input method is composing in the search field (its field editor holds marked text).
    var fieldIsComposing: Bool {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else { return false }
        return editor.hasMarkedText()
    }

    /// Shows the panel on the display with the pointer and gives it the keyboard.
    func show() {
        generation += 1
        let token = generation
        let screens = NSScreen.screens
        guard let index = LookoutPanelGeometry.screenIndex(containing: NSEvent.mouseLocation,
                                                           frames: screens.map(\.frame)) else { return }
        panelFrame = LookoutPanelGeometry.panelFrame(in: screens[index].visibleFrame)
        window.setFrame(LookoutPanelGeometry.windowFrame(around: panelFrame), display: false)
        isVisible = true
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { model.phase = .entering }
        installMonitors()
        window.orderFrontRegardless()
        window.makeKey()
        // Spring to rest on the next turn, once SwiftUI has drawn the entering pose in the newly placed window.
        DispatchQueue.main.async { [weak self] in
            guard let self, generation == token else { return }
            let model = self.model
            withAnimation(LookoutPanelMotion.present(reduceMotion: model.reduceMotion)) { model.phase = .shown }
        }
    }

    /// Animates the panel away and orders it out; `completion` runs once it's gone.
    func close(animated: Bool = true, completion: (() -> Void)? = nil) {
        guard isVisible else { completion?(); return }
        generation += 1
        let token = generation
        removeMonitors()
        let finish = { [weak self] in
            guard let self, generation == token else { return }
            isVisible = false
            window.makeFirstResponder(nil)
            window.orderOut(nil)
            completion?()
        }
        guard animated else { finish(); return }
        withAnimation(LookoutPanelMotion.dismiss(reduceMotion: model.reduceMotion)) {
            model.phase = .leaving
        } completion: {
            finish()
        }
    }

    /// While the app picker is up the panel sits at the normal level, so the picker (a normal window of DOKK's)
    /// shows above it; it floats again afterwards.
    func setLowered(_ lowered: Bool) {
        window.level = lowered ? .normal : .floating
        if !lowered, isVisible { window.makeKey() }
    }

    /// Removes monitors and the content. The controller must not be used afterwards.
    func stop() {
        close(animated: false)
        keyDown = nil; outsideClick = nil; resignedKey = nil
        window.resignedKey = nil
        window.contentView = nil
    }

    // MARK: Monitors

    private func installMonitors() {
        removeMonitors()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === window else { return event }
            return keyDown?(event) == true ? nil : event
        }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return event }
            if isInsideGlass(event) { return event }
            // Sheets and child windows of the panel (the app picker is not one) belong to it.
            if let other = event.window, other !== window, other.sheetParent === window || other.parent === window {
                return event
            }
            outsideClick?(event)
            // A click on the shadow margin only closes; one in another DOKK window goes on to it.
            return event.window === window ? nil : event
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated { self?.outsideClick?(nil) }
        }
    }

    private func removeMonitors() {
        for monitor in [keyMonitor, localMouseMonitor, globalMouseMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(monitor)
        }
        keyMonitor = nil
        localMouseMonitor = nil
        globalMouseMonitor = nil
    }

    /// A click in the panel's window inside the rounded glass. `locationInWindow` is in the window's coordinates
    /// (origin bottom left); the glass is the window inset by the shadow margin.
    private func isInsideGlass(_ event: NSEvent) -> Bool {
        guard event.window === window else { return false }
        let glass = CGRect(origin: .zero, size: window.frame.size)
            .insetBy(dx: LookoutPanelGeometry.shadowMargin, dy: LookoutPanelGeometry.shadowMargin)
        let path = CGPath(roundedRect: glass, cornerWidth: LookoutPanelStyle.cornerRadius,
                          cornerHeight: LookoutPanelStyle.cornerRadius, transform: nil)
        return path.contains(event.locationInWindow)
    }
}
