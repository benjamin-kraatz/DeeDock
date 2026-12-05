import AppKit
import SwiftUI

/// The Lookout panel's window: borderless and non-activating, so the app in front stays in front (its menu bar, its
/// selection, the app "Paste in …" names) while the panel takes the keyboard. It can become key, never main.
///
/// It floats over normal windows on every Space, full-screen ones included, and as a transient window Mission Control
/// hides it rather than leaving it over the overview.
final class LookoutPanelWindow: NSPanel {
    /// Called after the panel stops being key.
    var resignedKey: (() -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        title = "Lookout"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        resignedKey?()
    }

    /// Escape that no view consumed. The key monitor handles Escape first; this keeps AppKit from beeping.
    override func cancelOperation(_ sender: Any?) {}
}

/// Hosts the panel's SwiftUI content and takes the first click without activating DOKK, so a click on a row selects
/// it at once.
final class LookoutPanelHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
