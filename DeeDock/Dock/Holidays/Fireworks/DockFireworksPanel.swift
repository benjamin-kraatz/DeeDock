import AppKit
import SwiftUI

/// A click-through window over one whole display that the fireworks draw in.
///
/// Borderless and non-activating, it never becomes key or main, ignores the mouse, and has no
/// shadow or background, so it cannot take focus or clicks from what is under it. It sits one
/// level above the docks (`.floating`), so rockets rise over app windows and the dock glass, and
/// joins every Space, including full-screen ones, without showing in the window cycle.
final class DockFireworksPanel: NSPanel {
    /// Makes a panel covering `frame`, a display frame in AppKit screen coordinates.
    init(frame: CGRect, scene: DockFireworksScene) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let hosting = NSHostingView(rootView: DockFireworksView(scene: scene))
        hosting.sizingOptions = []
        hosting.setAccessibilityElement(false)
        contentView = hosting
        setFrame(frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Orders the panel out and drops its SwiftUI content, so the scene and its timeline go too.
    func discard() {
        orderOut(nil)
        contentView = nil
        close()
    }
}
