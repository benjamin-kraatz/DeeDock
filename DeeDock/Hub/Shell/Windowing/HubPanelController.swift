import AppKit
import SwiftUI

/// Owns the Hub's window: its frame, the open and close transitions, and the key monitor that
/// exists only while the Hub is on screen.
///
/// ## Geometry
/// AppKit owns the window frame and SwiftUI's glass fills it. The open and close transitions scale
/// the glass inside the window about ``HubShellState/transitionOrigin`` while the window fades, so
/// its traffic lights and shadow come and go with the glass.
///
/// ## Remembering the frame
/// ``frameChanged`` reports only frames that come from the person, or a window manager acting for
/// them. Frames set here and the ones macOS picks when displays change are not reported, so
/// unplugging a display never overwrites where the Hub was left on it.
@MainActor
final class HubPanelController {
    private let panel: HubPanel
    private let state: HubShellState
    private var keyMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    /// Bumped by every show and close, so a stale animation completion does nothing.
    private var generation = 0
    /// The last frame this controller set, macOS chose, or ``frameChanged`` reported.
    private var knownFrame = CGRect.zero
    /// True while ``move(to:)`` animates the window.
    private var isMoving = false
    /// Waits for a drag or resize to rest before reporting it.
    private var frameReport: Task<Void, Never>?
    /// Runs for a moment after displays change, while macOS moves windows to where they fit.
    private var displaySettling: Task<Void, Never>?

    /// True from ``show(at:)`` until the Hub starts to close. A Hub that is still fading out counts
    /// as closed, so a click on its tile opens it again instead of raising a window about to go away.
    private(set) var isVisible = false
    /// Key-down events while the panel is key, before any view sees them. Returning true consumes
    /// the event.
    var keyDown: ((NSEvent) -> Bool)?
    /// The traffic-light close button.
    var closeRequested: (() -> Void)?
    /// The window gained or lost keyboard focus.
    var focusChanged: ((Bool) -> Void)?
    /// The person moved or resized the window. Called once it rests, and before the Hub closes.
    var frameChanged: ((CGRect) -> Void)?

    /// - Parameter content: The Hub's root view. It is hosted for the app's lifetime and reads
    ///   `state` for its transitions.
    init<Content: View>(state: HubShellState, content: Content) {
        self.state = state
        panel = HubPanel(contentRect: CGRect(origin: .zero, size: HubStyle.defaultSize),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable, .nonactivatingPanel,
                                     .fullSizeContentView],
                         backing: .buffered, defer: true)
        panel.title = String(localized: .hubTitle)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.animationBehavior = .none
        panel.minSize = HubStyle.minimumSize
        panel.level = .normal
        // One window that comes to the person: opening it, or clicking its tile, on another Space or
        // over a full-screen app shows it there instead of switching Spaces.
        panel.collectionBehavior = [.managed, .moveToActiveSpace, .participatesInCycle, .fullScreenAuxiliary]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        // An empty unified toolbar makes the transparent title bar 52 points tall. That is what
        // lets ``placeTrafficLights()`` move the buttons onto the 58-point header while they stay
        // inside the title bar's hit region; a bare 28-point title bar would clip their clicks.
        // Content under a transparent title bar receives its own clicks; the header's drag
        // gesture (see `HubHeaderView`) moves the window from the rest of the header.
        let toolbar = NSToolbar(identifier: "hub")
        toolbar.allowsUserCustomization = false
        panel.toolbar = toolbar
        panel.toolbarStyle = .unified
        panel.titlebarSeparatorStyle = .none
        let hosting = HubHostingView(rootView: content)
        hosting.sizingOptions = []
        // The Hub draws its own header where the window's title bar and toolbar sit, so
        // SwiftUI must not see them as a safe area. Otherwise a ScrollView at the top of a tab
        // (the Apps tab's browse grid) extends itself up under the title bar, over the header,
        // and takes every click meant for the tab switcher and search.
        hosting.safeAreaRegions = []
        // Not the content view itself: see `HubWindowContentView` for the window resize this prevents.
        panel.contentView = HubWindowContentView(hosting: hosting)
        receivePointerEventsOnTransparentPixels()
        panel.closeRequested = { [weak self] in self?.closeRequested?() }
        observe([NSWindow.didMoveNotification, NSWindow.didResizeNotification], of: panel) { $0.frameDidChange() }
        // AppKit re-tiles the title bar on every resize and key change, putting the traffic lights
        // back where it wants them; the Hub puts them back on its header right after.
        observe([NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification],
                of: panel) { $0.placeTrafficLights() }
        observe([NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification], of: panel) {
            $0.focusChanged?($0.panel.isKeyWindow)
        }
        observe([NSApplication.didChangeScreenParametersNotification], of: nil) { $0.displaysDidChange() }
    }

    private func observe(_ names: [Notification.Name], of object: AnyObject?,
                         _ action: @escaping @MainActor (HubPanelController) -> Void) {
        for name in names {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) {
                [weak self] _ in MainActor.assumeIsolated { if let self { action(self) } }
            })
        }
    }

    /// The window, for focus checks by the owner.
    var window: NSWindow { panel }

    /// The SwiftUI hosting view, to make first responder when focus leaves a text field.
    var contentResponder: NSView? { (panel.contentView as? HubWindowContentView)?.hosting }

    // MARK: - Show and close

    /// Shows the Hub at `frame` and makes it key.
    func show(at frame: CGRect) {
        generation += 1
        let token = generation
        isMoving = false
        isVisible = true
        readAccessibilityOptions()
        place(frame)
        // Start from the entering pose with no animation, then spring to rest on the next turn of
        // the run loop, once SwiftUI has rendered the starting pose in the newly sized window.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { state.phase = .entering }
        installKeyMonitor()
        fade(to: 0, duration: 0)
        panel.orderFrontRegardless()
        receivePointerEventsOnTransparentPixels()
        placeTrafficLights()
        // Opening is a deliberate request, so DOKK activates and the search field gets a normal
        // field editor. Hover never reaches this path.
        ExplicitWindowPresenter.shared.present(panel)
        DispatchQueue.main.async { [weak self] in
            guard let self, generation == token else { return }
            // AppKit has created and tiled the title bar's buttons by now.
            placeTrafficLights()
            fade(to: 1, duration: HubStyle.openFadeDuration)
            let animation: Animation = state.reduceMotion ? .easeOut(duration: 0.15) : HubStyle.motion
            withAnimation(animation) { self.state.phase = .shown } completion: { [weak self] in
                guard let self, generation == token else { return }
                // macOS derives the shadow from the window's alpha, which was still in the entering pose.
                panel.invalidateShadow()
            }
        }
    }

    /// Brings the Hub to the front and makes it key, on the current Space and out of the Dock.
    func bringToFront() {
        guard isVisible else { return }
        ExplicitWindowPresenter.shared.present(panel)
    }

    /// True when another normal window lies over part of the Hub.
    ///
    /// Keyboard focus does not answer this: the Hub can stay key behind the frontmost app's windows.
    /// Asks the window server, so call it for a click, never while rendering or tracking the pointer.
    var isCovered: Bool {
        guard isVisible, panel.windowNumber > 0 else { return false }
        let id = CGWindowID(panel.windowNumber)
        func bounds(_ info: [String: Any]) -> CGRect? {
            (info[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
        }
        guard let own = (CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]])?.first,
              let frame = bounds(own),
              let above = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow, .excludeDesktopElements], id)
                as? [[String: Any]] else { return false }
        return above.contains { info in
            (info[kCGWindowLayer as String] as? Int) == 0 && (info[kCGWindowAlpha as String] as? Double ?? 0) > 0
                && bounds(info)?.intersects(frame) == true
        }
    }

    /// Glides the open window to `frame`, without reporting it to ``frameChanged``.
    func move(to frame: CGRect) {
        guard isVisible else { return }
        guard !state.reduceMotion else {
            place(frame)
            return
        }
        let token = generation
        frameReport?.cancel()
        frameReport = nil
        isMoving = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = HubStyle.moveDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(frame, display: true)
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == token else { return }
                self.isMoving = false
                self.knownFrame = self.panel.frame
            }
        }
    }

    /// Reports a frame the person changed so recently that it has not rested yet. Call before
    /// closing, so a quick drag followed by ⌘W is still remembered.
    func flushFrameReport() {
        guard frameReport != nil else { return }
        frameReport?.cancel()
        reportFrame()
    }

    /// Animates the Hub away and orders it out.
    func close() {
        guard isVisible else { return }
        generation += 1
        let token = generation
        endPresentation()
        // Reduce Motion: only the fade. Otherwise a quick ease-in toward the tile as well.
        let duration = state.reduceMotion ? 0.12 : HubStyle.closeDuration
        withAnimation(.easeIn(duration: duration)) { state.phase = .leaving }
        // The fade ends the close, not SwiftUI's animation: under Reduce Motion that one has nothing
        // to animate and would complete at once.
        fade(to: 0, duration: duration) { [weak self] in
            guard let self, generation == token else { return }
            panel.orderOut(nil)
        }
    }

    /// Hides immediately, for moving the Hub to another display and for teardown.
    func closeImmediately() {
        guard isVisible else { return }
        generation += 1
        endPresentation()
        state.phase = .entering
        panel.orderOut(nil)
    }

    private func endPresentation() {
        isVisible = false
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        frameReport?.cancel()
        frameReport = nil
        ExplicitWindowPresenter.shared.cancel(panel)
    }

    /// Fades the whole window. A new fade replaces one still running.
    private func fade(to alpha: CGFloat, duration: TimeInterval, completion: (@MainActor () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { completion?() }
        }
    }

    /// Copies Reduce Motion, Reduce Transparency, and Increase Contrast from the workspace into the
    /// shell state. Called on every open and again when the display options change, so an open Hub
    /// follows them.
    func readAccessibilityOptions() {
        let workspace = NSWorkspace.shared
        state.reduceMotion = workspace.accessibilityDisplayShouldReduceMotion
        state.reduceTransparency = workspace.accessibilityDisplayShouldReduceTransparency
        state.increaseContrast = workspace.accessibilityDisplayShouldIncreaseContrast
    }

    // MARK: - Frame

    private func place(_ frame: CGRect) {
        frameReport?.cancel()
        frameReport = nil
        knownFrame = frame
        panel.setFrame(frame, display: true)
        knownFrame = panel.frame
    }

    /// A move or resize, from any source. Waits for it to rest, so a drag is saved once.
    private func frameDidChange() {
        guard isVisible, !isMoving, displaySettling == nil, panel.frame != knownFrame else { return }
        frameReport?.cancel()
        frameReport = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            self?.reportFrame()
        }
    }

    private func reportFrame() {
        frameReport = nil
        guard isVisible, panel.frame != knownFrame else { return }
        knownFrame = panel.frame
        frameChanged?(panel.frame)
    }

    /// Displays were connected, disconnected, or rearranged. macOS may already have moved the
    /// window or do so shortly after; neither is the person's choice.
    private func displaysDidChange() {
        frameReport?.cancel()
        frameReport = nil
        displaySettling?.cancel()
        displaySettling = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard let self else { return }
            knownFrame = panel.frame
            displaySettling = nil
        }
    }

    // MARK: - Window

    /// Makes the whole window frame take its own clicks and scrolls.
    ///
    /// A non-opaque window with a clear background is hit-tested by alpha: the window server sends
    /// events on fully transparent pixels to the window behind it. Liquid Glass is composited by the
    /// window server rather than drawn into the window's backing, so every gap between tiles, rows,
    /// and header controls counts as transparent. Without this, a click or scroll over empty glass
    /// reached the app behind the Hub. Only an explicit `false` turns alpha hit-testing off, so it is
    /// set again once the window exists on screen (the panel is deferred).
    /// `DockPopoverPanelController` does the same for glass popovers.
    private func receivePointerEventsOnTransparentPixels() {
        panel.ignoresMouseEvents = false
    }

    /// Where the mockup's header puts the close button: 20 points in, then 8-point gaps.
    private static let trafficLightLeading: CGFloat = 20
    private static let trafficLightPitch: CGFloat = 20

    /// Moves the standard window buttons onto the Hub's header: the close button 20 points from
    /// the leading edge, 8-point gaps, all centered on the 58-point header, left of the wordmark.
    ///
    /// AppKit tiles the buttons for its own 52-point title bar (3 points too high for the header)
    /// on each resize and key change; this runs after each of those.
    private func placeTrafficLights() {
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        // Window coordinates: origin at the window's bottom-left, y up.
        let centerY = panel.frame.height - HubStyle.headerHeight / 2
        for (index, type) in buttons.enumerated() {
            guard let button = panel.standardWindowButton(type), let superview = button.superview else { continue }
            let size = button.frame.size
            let centerX = Self.trafficLightLeading + size.width / 2 + CGFloat(index) * Self.trafficLightPitch
            let center = superview.convert(NSPoint(x: centerX, y: centerY), from: nil)
            let origin = NSPoint(x: (center.x - size.width / 2).rounded(), y: (center.y - size.height / 2).rounded())
            if button.frame.origin != origin { button.setFrameOrigin(origin) }
        }
    }

    private func installKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === panel else { return event }
            return keyDown?(event) == true ? nil : event
        }
    }

    /// Removes the monitor, observers, and pending work. The controller must not be used afterwards.
    func stop() {
        closeImmediately()
        // Also ends a close that is still fading.
        generation += 1
        panel.orderOut(nil)
        displaySettling?.cancel()
        displaySettling = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        keyDown = nil; closeRequested = nil; focusChanged = nil; frameChanged = nil
        panel.closeRequested = nil
        panel.contentView = nil
    }
}
