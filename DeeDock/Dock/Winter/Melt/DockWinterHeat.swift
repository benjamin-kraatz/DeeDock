import CoreGraphics
import Foundation

/// How hot the Mac runs, on a 0 to 100 scale, and how fast that melts DOKK Winter's snow.
/// Tuned in `docs/mockups/dokk-melt.html`.
///
/// macOS has no public API for temperatures in degrees. Its thermal state has four steps, so each
/// step sets a floor and CPU load fills in between them: the hotter the Mac runs, the higher the
/// heat, and a Mac whose thermal state never leaves Nominal can still melt its snow under load.
nonisolated enum DockWinterHeat {
    /// Heat where snow starts to melt.
    static let meltThreshold: CGFloat = 70
    /// Time constant, in seconds, of the snow warming toward the heat. A short CPU spike barely
    /// warms it; a long build does.
    static let warmUp: CGFloat = 30
    /// Time constant, in seconds, of the snow cooling back down.
    static let coolDown: CGFloat = 50
    /// Seconds a full drift takes to melt away at melt rate 1, the Serious step.
    static let capMeltTime: CGFloat = 300
    /// Frost lost per second at melt rate 1, as a share of its full growth.
    static let frostThaw: CGFloat = 0.006
    /// Frost regained per second once the snow has cooled.
    static let frostRegrow: CGFloat = 0.002
    /// Seconds after melting stops before water freezes and the snow builds back.
    static let refreezeDelay: CGFloat = 1.2
    static let regrowDelay: CGFloat = 2

    /// The heat for a thermal state and a CPU load between 0 and 100.
    static func heat(thermal: ProcessInfo.ThermalState, cpuLoad: Double) -> CGFloat {
        let floor = self.floor(thermal)
        let load = CGFloat(min(100, max(0, cpuLoad)))
        // Once the Mac itself says it runs hot, more load still adds a little on top.
        let hot = floor >= 78 ? floor + load * 0.08 : floor
        return min(100, max(hot, load))
    }

    /// The heat each thermal step stands for at least.
    static func floor(_ thermal: ProcessInfo.ThermalState) -> CGFloat {
        switch thermal {
        case .nominal: 0
        case .fair: 55
        case .serious: 78
        case .critical: 92
        @unknown default: 0
        }
    }

    /// How fast the snow melts at `warmth`, the heat the snow has warmed to: nothing below
    /// ``meltThreshold``, then about 0.9 at the Serious floor, rising faster than the heat to 3 at 100.
    static func meltRate(warmth: CGFloat) -> CGFloat {
        guard warmth >= meltThreshold else { return 0 }
        return 0.3 + 2.7 * pow(min(1, (warmth - meltThreshold) / (100 - meltThreshold)), 1.2)
    }

    /// How wet and glossy the snow looks at `warmth`, 0 to 1. It starts to glisten from 50,
    /// before anything drips.
    static func wetness(warmth: CGFloat) -> CGFloat {
        let t = min(1, max(0, (warmth - 50) / 22))
        return t * t * (3 - 2 * t)
    }
}
