import CoreGraphics
import Foundation

/// A colour for holiday light: a bulb, a glint, a spark, or a rocket's burst.
nonisolated enum DockHolidayTint: Equatable, Sendable {
    /// Red, green, and blue from 0 to 1.
    case rgb(CGFloat, CGFloat, CGFloat)
    /// A new hue for every spark. The DOKK tile fires these.
    case rainbow

    /// Warm gold, for icons without a saturated colour of their own.
    static let gold = DockHolidayTint.rgb(1, 0.824, 0.478)

    /// A bright version of an icon's sampled tint, light enough to glow on dark and light glass.
    /// Nil or an untinted colour gives ``gold``.
    init(_ color: DockIslandColor?) {
        // A NaN hue is the accent colour, which has no fixed hue to glow in.
        guard let color, !color.hue.isNaN, color.saturation > 0.05 else { self = .gold; return }
        self = Self.hsl(hue: color.hue / 360, saturation: max(0.75, color.saturation), lightness: 0.64)
    }

    /// One concrete colour. A rainbow takes `random`, from 0 to 1, as its hue.
    func resolved(random: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .rgb(let r, let g, let b): (r, g, b)
        case .rainbow:
            if case .rgb(let r, let g, let b) = Self.hsl(hue: random, saturation: 0.95, lightness: 0.66) { (r, g, b) } else { (1, 1, 1) }
        }
    }

    /// HSL to RGB, every component from 0 to 1.
    static func hsl(hue: Double, saturation: Double, lightness: Double) -> DockHolidayTint {
        let a = saturation * min(lightness, 1 - lightness)
        func channel(_ n: Double) -> CGFloat {
            let k = (n + hue * 12).truncatingRemainder(dividingBy: 12)
            return CGFloat(lightness - a * max(-1, min(k - 3, 9 - k, 1)))
        }
        return .rgb(channel(0), channel(8), channel(4))
    }
}

/// One dock tile as the holiday layer sees it: its identity for launches, and its colour.
struct DockHolidayIcon: Equatable {
    /// The slot's hit identity, such as `app:<bundle id>`.
    var id: String
    var tint: DockHolidayTint
}

/// A press on a holiday part that takes clicks (the hat, the cable's controller, the plug, or the
/// outlet), followed while the button stays down. Panel content coordinates, like
/// ``DockInteraction/pointer``.
struct DockHolidayGrab: Equatable {
    /// Grows with every press, so the overlay can tell a new press from a moved one.
    var serial: Int
    /// Where the press landed. The part it hit is decided from this, even when the pointer has
    /// already moved on by the overlay's next frame.
    var start: CGPoint
    /// Where the pointer is now.
    var point: CGPoint
    /// True once the button is up. The last point is where it was released.
    var released: Bool
}

/// An app launch from one of this dock's tiles. `serial` grows with every launch.
struct DockHolidayLaunch: Equatable {
    var serial: Int
    /// The tile's slot identity, such as `app:<bundle id>`.
    var slotID: String
}

/// What one grab did this frame, in canvas coordinates. The overlay derives it from
/// ``DockHolidayGrab`` and hands it to the part that took the press.
nonisolated enum DockHolidayGrabPhase: Equatable {
    case began(CGPoint)
    case moved(CGPoint)
    case ended(CGPoint)
}

/// Everything a holiday part needs to step and draw one frame. Top-left canvas coordinates,
/// for a bottom dock: the holiday layer draws nothing on other edges.
nonisolated struct DockHolidayFrame {
    /// Seconds since the last frame, capped so a stall does not explode the physics.
    var dt: CGFloat
    /// Seconds on a steady clock, for twinkles and flicker that must not jump between frames.
    var time: Double
    /// Glass surfaces at their current, sprung size, in island order.
    var surfaces: [CGRect]
    /// The same surfaces at rest. The outlet and the candle sprig anchor to these, so they stay
    /// put while magnification widens the glass.
    var restingSurfaces: [CGRect]
    var cornerRadius: CGFloat
    /// Icon squares at their current size, one per tile, in dock order.
    var icons: [CGRect]
    /// One per entry of `icons`.
    var tiles: [DockHolidayIcon]
    /// The pointer, or nil off the dock.
    var pointer: CGPoint?
    /// The pointer's velocity in points per second, zero off the dock.
    var pointerVelocity: CGVector
    /// The dock's resting icon size over 48, the size the mockup was tuned at.
    var scale: CGFloat
    /// Whether anything moves. False draws one still frame (Reduce Motion, Low Power Mode).
    var animates: Bool
    /// Whether the winter cap is on the glass, so parts rest on the snow rather than the glass.
    var snowCap: Bool
    var canvasSize: CGSize
    var dark: Bool

    /// The surface under canvas `x`, if any.
    func surfaceIndex(atX x: CGFloat) -> Int? {
        surfaces.firstIndex { x >= $0.minX && x <= $0.maxX }
    }

    /// The radius the glass corners are drawn with on `surface`.
    func radius(of surface: CGRect) -> CGFloat {
        min(cornerRadius, min(surface.width, surface.height) / 2)
    }

    /// The top of the glass at canvas `x` on surface `index`, following its rounded corners.
    func glassTop(atX x: CGFloat, surface index: Int) -> CGFloat {
        let surface = surfaces[index]
        let local = min(max(x - surface.minX, 0), surface.width)
        return surface.minY + DockWinterDrift.edgeY(local, width: surface.width, radius: radius(of: surface))
    }

    /// The top of the snow at canvas `x` on surface `index`, or of the glass without a cap. Uses
    /// the cap's resting drift, which ``DockWinterField`` seeds the same way per surface.
    func snowTop(atX x: CGFloat, surface index: Int) -> CGFloat {
        let top = glassTop(atX: x, surface: index)
        guard snowCap else { return top }
        let surface = surfaces[index]
        let local = min(max(x - surface.minX, 0), surface.width)
        let drift = DockHolidayFrame.drift(index)
        return top - drift.height(local, width: surface.width, radius: radius(of: surface))
    }

    /// The tile tint nearest canvas `x`, gold on an empty dock.
    func tint(nearX x: CGFloat) -> DockHolidayTint {
        var best: Int?
        var distance = CGFloat.infinity
        for (index, icon) in icons.enumerated() where abs(icon.midX - x) < distance {
            distance = abs(icon.midX - x)
            best = index
        }
        return best.flatMap { $0 < tiles.count ? tiles[$0].tint : nil } ?? .gold
    }

    /// Resting drifts, seeded like ``DockWinterField``'s so the lights lie on the snow that is drawn.
    private static func drift(_ index: Int) -> DockWinterDrift {
        if index < drifts.count { return drifts[index] }
        return DockWinterDrift(seed: 0x5A0_0000 &+ UInt64(index) &* 977)
    }

    private static let drifts: [DockWinterDrift] = (0..<12).map { DockWinterDrift(seed: 0x5A0_0000 &+ UInt64($0) &* 977) }
}

/// Small deterministic noise for flicker and twinkle phases, so a bulb keeps its rhythm.
nonisolated func dockHolidayHash(_ n: Double) -> Double {
    let s = sin(n * 12.9898 + 78.233) * 43758.5453
    return s - floor(s)
}
