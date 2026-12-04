import CoreGraphics

/// Small deterministic generator so a surface's drift shape and frost stay put between frames
/// and launches. SplitMix64.
nonisolated struct DockWinterRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in `0..<1`.
    mutating func unit() -> CGFloat { CGFloat(next() >> 11) / CGFloat(1 << 53) }
}

/// The snow resting on one glass surface's top edge, as a height field across its width.
///
/// Coordinates are a bottom dock's: x runs along the surface from its leading edge, and heights
/// rise above the glass's top edge. `fill` holds each column's share of its resting height, so a
/// surface that widens under magnification keeps its drift without resampling.
nonisolated struct DockWinterDrift: Equatable {
    /// Per column, 0 for bare glass, 1 for a full drift, up to ``maxFill`` with landed flakes.
    var fill: [CGFloat]
    private let phases: (CGFloat, CGFloat, CGFloat)
    private let drips: [(x: CGFloat, depth: CGFloat, width: CGFloat)]

    /// Landed flakes can pile a little higher than the resting drift.
    static let maxFill: CGFloat = 1.35

    init(seed: UInt64, bins: Int = DockWinterStyle.bins) {
        var random = DockWinterRandom(seed: seed)
        phases = (random.unit() * 6.28, random.unit() * 6.28, random.unit() * 6.28)
        var drips: [(x: CGFloat, depth: CGFloat, width: CGFloat)] = []
        var x: CGFloat = 8
        while x < 2400 {
            drips.append((x, 1.5 + random.unit() * 2, 2.5 + random.unit() * 3))
            x += 40 + random.unit() * 50
        }
        self.drips = drips
        fill = Array(repeating: 1, count: bins)
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.fill == rhs.fill }

    /// The glass's rounded top contour at `x`, measured down from the surface's top edge.
    static func edgeY(_ x: CGFloat, width: CGFloat, radius: CGFloat) -> CGFloat {
        let inset = x < radius ? radius - x : (x > width - radius ? x - (width - radius) : 0)
        guard inset > 0 else { return 0 }
        return radius - (max(0, radius * radius - inset * inset)).squareRoot()
    }

    /// How much snow the glass holds at `x`: 1 where it is level, falling to 0 where the corner
    /// curve is steeper than ``DockWinterStyle/holdSlope``, so snow slides off rounded ends.
    static func hold(_ x: CGFloat, width: CGFloat, radius: CGFloat) -> CGFloat {
        let inset = x < radius ? radius - x : (x > width - radius ? x - (width - radius) : 0)
        guard inset > 0 else { return 1 }
        let rise = max(1e-3, radius * radius - inset * inset).squareRoot()
        return min(1, max(0, 1 - (inset / rise) / DockWinterStyle.holdSlope))
    }

    func bin(_ x: CGFloat, width: CGFloat) -> Int {
        guard width > 0 else { return 0 }
        return min(fill.count - 1, max(0, Int(x / width * CGFloat(fill.count))))
    }

    /// Resting drift shape before fill and slide-off, between about 0.24 and 1.
    func shape(_ x: CGFloat) -> CGFloat {
        0.62 + 0.2 * sin(x / 34 + phases.0) + 0.12 * sin(x / 13 + phases.1) + 0.06 * sin(x / 5.3 + phases.2)
    }

    /// Snow height above the glass at `x`.
    func height(_ x: CGFloat, width: CGFloat, radius: CGFloat, depth: CGFloat = DockWinterStyle.capDepth) -> CGFloat {
        depth * shape(x) * fill[bin(x, width: width)] * Self.hold(x, width: width, radius: radius)
    }

    /// How far the drift hangs below the glass edge at `x`, including its drips.
    func overhang(_ x: CGFloat, width: CGFloat, radius: CGFloat, depth: CGFloat = DockWinterStyle.capDepth) -> CGFloat {
        let height = height(x, width: width, radius: radius, depth: depth)
        guard height > 0 else { return 0 }
        var drip: CGFloat = 0
        for item in drips where abs(x - item.x) < item.width * 3 {
            let t = (x - item.x) / item.width
            drip = max(drip, item.depth * exp(-t * t))
        }
        let body = min(1, height / 1.2)
        return (DockWinterStyle.overhang + drip * min(1, height / depth))
            * Self.hold(x, width: width, radius: radius).squareRoot() * body
    }
}
