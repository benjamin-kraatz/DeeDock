import AppKit

/// Places a tile's context menu beside the dock, centered on the tile, wherever the click landed.
///
/// All rectangles are AppKit screen coordinates.
enum DockContextMenuPlacement {
    /// Space between the dock and the menu.
    static let gap: CGFloat = 6
    /// `NSMenu.popUp(positioning:at:in:)` puts the first item at the given point, and the menu's
    /// own edge sits this far above it. Measured on macOS 27.
    static let menuTopInset: CGFloat = 5

    /// The menu's frame on the inward side of the dock.
    /// - Parameters:
    ///   - tile: The tile that was clicked. A magnified tile can reach past the glass.
    ///   - glass: The dock's painted surface, or nil when it is not known.
    ///   - visible: The visible frame of the dock's display. The menu stays inside it, so its
    ///     position never falls on a neighbouring display.
    static func frame(menuSize size: CGSize, tile: CGRect, glass: CGRect?, edge: DockEdge,
                      visible: CGRect) -> CGRect {
        let dock = glass.map { tile.union($0) } ?? tile
        var origin = switch edge {
        case .bottom: CGPoint(x: tile.midX - size.width / 2, y: dock.maxY + gap)
        case .top: CGPoint(x: tile.midX - size.width / 2, y: dock.minY - gap - size.height)
        case .left: CGPoint(x: dock.maxX + gap, y: tile.midY - size.height / 2)
        case .right: CGPoint(x: dock.minX - gap - size.width, y: tile.midY - size.height / 2)
        }
        origin.x = max(min(origin.x, visible.maxX - size.width), visible.minX)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
        return CGRect(origin: origin, size: size)
    }
}

extension NSMenu {
    /// Opens this menu beside the dock, centered on `tile`, and returns once it closes.
    /// - Parameters:
    ///   - tile: The view covering the clicked tile, in the dock's panel.
    ///   - interaction: The dock's state, which knows the edge and where the glass is.
    @MainActor
    func popUp(besideDockTile tile: NSView, interaction: DockInteraction?) {
        guard let window = tile.window, let screen = window.screen else { return }
        let glass = interaction.flatMap { interaction -> CGRect? in
            guard !interaction.surfaceRect.isEmpty else { return nil }
            // `surfaceRect` is relative to the dock's content, which auto-hide can inset in the panel.
            return DockEdge.screenRect(interaction.surfaceRect.offsetBy(dx: interaction.contentOrigin.x,
                                                                        dy: interaction.contentOrigin.y),
                                       in: window.frame)
        }
        let frame = DockContextMenuPlacement.frame(
            menuSize: size,
            tile: window.convertToScreen(tile.convert(tile.bounds, to: nil)),
            glass: glass,
            edge: interaction?.layout.edge ?? .bottom,
            visible: screen.visibleFrame
        )
        popUp(positioning: nil,
              at: CGPoint(x: frame.minX, y: frame.maxY - DockContextMenuPlacement.menuTopInset),
              in: nil)
    }
}
