import CoreGraphics

/// Where the person left the Hub window: its size, and its position on one display.
///
/// Kept per dock (``HubShellPreferences/placements``), so every display's DOKK tile brings the Hub
/// back to the place it was last left from there.
struct HubWindowPlacement: Codable, Equatable {
    /// Stable identity of the display the window was on, never a screen-array index.
    var displayID: String
    /// The window's lower-left corner measured from the display frame's lower-left corner.
    /// Relative, so rearranging displays does not move the window to another one.
    var offset: CGPoint
    var size: CGSize

    /// The placement that brings a window back to `frame` on `display`.
    init(frame: CGRect, on display: HubDisplay) {
        displayID = display.id
        offset = CGPoint(x: frame.minX - display.frame.minX, y: frame.minY - display.frame.minY)
        size = frame.size
    }
}

/// One connected display, as the Hub's placement needs it. Frames are AppKit screen coordinates.
struct HubDisplay: Equatable {
    /// Stable display identity.
    var id: String
    var frame: CGRect
    var visibleFrame: CGRect
}
