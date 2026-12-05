import CoreGraphics

/// Where the Lookout panel goes, in AppKit screen coordinates (points, y up, origin at the primary display's lower
/// left, so other displays may have negative origins). Pure: it reads only the frames it's given.
///
/// The panel centers horizontally on the display with the pointer and sits in its upper part: the space above it is
/// `topShare` of the space it leaves, as in the mockup (96 pt under a 28 pt menu bar on an 800 pt stage). It always
/// fits the visible frame (menu bar and Dock excluded), shrinking on a small display. The window is the panel plus a
/// transparent `shadowMargin` all round, so the glass's shadow isn't clipped; clicks there pass through to what's
/// underneath.
nonisolated enum LookoutPanelGeometry {
    /// The mockup's panel.
    static let panelSize = CGSize(width: 900, height: 560)
    /// The smallest the panel shrinks to on a small display.
    static let minimumSize = CGSize(width: 620, height: 400)
    /// Room for the shadow around the glass: its far shadow (36 pt blur, 22 pt down, `LookoutPanelShadow`) has faded
    /// out before the window's bottom edge.
    static let shadowMargin: CGFloat = 72
    /// The least space between the panel and the visible frame's edges.
    static let screenMargin: CGFloat = 24
    /// The share of the leftover height above the panel.
    static let topShare: CGFloat = 0.32

    /// The glass's frame on a display with visible frame `visible`.
    static func panelFrame(in visible: CGRect) -> CGRect {
        let width = max(min(panelSize.width, visible.width - 2 * screenMargin), min(minimumSize.width, visible.width))
        let height = max(min(panelSize.height, visible.height - 2 * screenMargin),
                         min(minimumSize.height, visible.height))
        let leftover = max(0, visible.height - height)
        let gap = min(max(screenMargin, (leftover * topShare).rounded()), leftover)
        return CGRect(x: (visible.midX - width / 2).rounded(), y: visible.maxY - gap - height, width: width,
                      height: height)
    }

    /// The window around the glass.
    static func windowFrame(around panel: CGRect) -> CGRect {
        panel.insetBy(dx: -shadowMargin, dy: -shadowMargin)
    }

    /// The display holding `point` (the pointer), else the first one. Frames are full frames, not visible ones, so a
    /// pointer on the menu bar or the Dock still counts.
    static func screenIndex(containing point: CGPoint, frames: [CGRect]) -> Int? {
        // `contains` leaves out the max edges; the pointer can rest on a display's top or right edge.
        frames.firstIndex { point.x >= $0.minX && point.x <= $0.maxX && point.y >= $0.minY && point.y <= $0.maxY }
            ?? (frames.isEmpty ? nil : 0)
    }
}
