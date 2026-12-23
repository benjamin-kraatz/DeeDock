import CoreGraphics
import Testing
@testable import DeeDock

@MainActor struct DockContextMenuPlacementTests {
    @Test("A tile's menu clears the dock, centers on the tile, and stays on its display", arguments: DockEdge.allCases)
    func placement(edge: DockEdge) {
        let visible = CGRect(x: -1800, y: -400, width: 1600, height: 1000)
        let size = CGSize(width: 240, height: 300)
        let depth = edge.depth(of: visible.size), length = edge.length(of: visible.size)
        func screen(_ rect: CGRect) -> CGRect { DockEdge.screenRect(edge.rect(rect, depth: depth), in: visible) }
        let glass = screen(CGRect(x: 0, y: depth - 70, width: length, height: 60))
        // The first tile is magnified past the glass, and its centered menu would leave the display.
        for (along, centered) in [(CGFloat(500), true), (0, false)] {
            let tile = screen(CGRect(x: along, y: depth - 100, width: 80, height: 80))
            let menu = DockContextMenuPlacement.frame(menuSize: size, tile: tile, glass: glass, edge: edge, visible: visible)
            #expect(visible.contains(menu))
            #expect(!menu.intersects(tile.union(glass)))
            if centered { #expect(edge.isVertical ? menu.midY == tile.midY : menu.midX == tile.midX) }
        }
    }
}
