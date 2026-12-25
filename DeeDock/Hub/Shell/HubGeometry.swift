import SwiftUI

/// The dock the Hub opens from, in AppKit screen coordinates (origin at the lower left of the
/// primary display, y up).
///
/// `tile` and `dock` are *resting* frames, before magnification and while revealed. The live ones
/// grow and shift while the pointer is over the dock, which would move the default place around.
struct HubAnchor: Equatable {
    /// The resting DOKK tile. The Hub grows out of it when it opens.
    var tile: CGRect
    /// The dock's resting glass. The Hub's default place is beside it.
    var dock: CGRect
    /// The screen edge the dock sits on. The Hub opens away from it.
    var edge: DockEdge
    /// The visible frame of the dock's display.
    var visibleFrame: CGRect
}

/// Pure placement for the Hub window. Every frame is in AppKit screen coordinates, so displays
/// left of or below the primary one (negative origins) need no special case.
enum HubGeometry {
    /// The Hub's default place: beside the dock on the side away from its screen edge, centered
    /// along it.
    ///
    /// Stays inside the visible frame minus ``HubStyle/screenMargin`` and shrinks to the room there
    /// is, but never below ``HubStyle/minimumSize`` while the display can hold it. On a display too
    /// small for that beside the dock, the window overlaps the dock instead.
    static func defaultFrame(anchor: HubAnchor) -> CGRect {
        let ideal = HubStyle.defaultSize, gap = HubStyle.dockGap
        let dock = anchor.dock
        let available = anchor.visibleFrame.insetBy(dx: HubStyle.screenMargin, dy: HubStyle.screenMargin)
        // Room from the dock to the far side of the display.
        let room: CGSize = switch anchor.edge {
        case .bottom: CGSize(width: available.width, height: available.maxY - max(dock.maxY + gap, available.minY))
        case .top: CGSize(width: available.width, height: min(dock.minY - gap, available.maxY) - available.minY)
        case .left: CGSize(width: available.maxX - max(dock.maxX + gap, available.minX), height: available.height)
        case .right: CGSize(width: min(dock.minX - gap, available.maxX) - available.minX, height: available.height)
        }
        let minimum = HubStyle.minimumSize
        let size = CGSize(width: min(ideal.width, max(room.width, minimum.width), available.width),
                          height: min(ideal.height, max(room.height, minimum.height), available.height))
        let origin: CGPoint = switch anchor.edge {
        case .bottom: CGPoint(x: dock.midX - size.width / 2, y: dock.maxY + gap)
        case .top: CGPoint(x: dock.midX - size.width / 2, y: dock.minY - gap - size.height)
        case .left: CGPoint(x: dock.maxX + gap, y: dock.midY - size.height / 2)
        case .right: CGPoint(x: dock.minX - gap - size.width, y: dock.midY - size.height / 2)
        }
        return moved(CGRect(origin: origin, size: size), inside: available)
    }

    /// The remembered frame, resized and moved to fit its display's visible frame. Nil while that
    /// display is disconnected; the Hub then opens at its default place, and the placement stays for
    /// when the display is back.
    static func frame(for placement: HubWindowPlacement, displays: [HubDisplay]) -> CGRect? {
        guard let display = displays.first(where: { $0.id == placement.displayID }) else { return nil }
        let visible = display.visibleFrame, minimum = HubStyle.minimumSize
        let size = CGSize(width: min(max(placement.size.width, minimum.width), visible.width),
                          height: min(max(placement.size.height, minimum.height), visible.height))
        let origin = CGPoint(x: display.frame.minX + placement.offset.x, y: display.frame.minY + placement.offset.y)
        return moved(CGRect(origin: origin, size: size), inside: visible)
    }

    /// The display that shows most of `frame`, or nil when it is off every display.
    static func display(showing frame: CGRect, in displays: [HubDisplay]) -> HubDisplay? {
        displays
            .map { display -> (display: HubDisplay, area: CGFloat) in
                let overlap = display.frame.intersection(frame)
                return (display, overlap.isNull ? 0 : overlap.width * overlap.height)
            }
            .filter { $0.area > 0 }
            .max { $0.area < $1.area }?.display
    }

    /// The point of a window at `frame` nearest to `tile`, as a unit point of the window. The open
    /// and close transitions scale about it, so the Hub grows out of its tile wherever it is.
    static func origin(of tile: CGRect, in frame: CGRect) -> UnitPoint {
        guard frame.width > 0, frame.height > 0 else { return .bottom }
        // SwiftUI's unit space is y-down, the screen y-up.
        return UnitPoint(x: clamp((tile.midX - frame.minX) / frame.width, lower: 0, upper: 1),
                         y: clamp((frame.maxY - tile.midY) / frame.height, lower: 0, upper: 1))
    }

    private static func moved(_ frame: CGRect, inside bounds: CGRect) -> CGRect {
        CGRect(x: clamp(frame.minX, lower: bounds.minX, upper: bounds.maxX - frame.width),
               y: clamp(frame.minY, lower: bounds.minY, upper: bounds.maxY - frame.height),
               width: frame.width, height: frame.height)
    }

    /// Clamps without trapping when `upper < lower`; the lower bound wins, keeping the leading
    /// (or bottom) edge on screen.
    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        max(lower, min(value, upper))
    }
}
