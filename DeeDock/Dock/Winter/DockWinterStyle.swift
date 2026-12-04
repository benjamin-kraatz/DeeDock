import CoreGraphics

/// Tuned values from the approved mockup (`docs/mockups/dokk-winter.html`), in points and seconds.
nonisolated enum DockWinterStyle {
    /// Tallest drift above the glass edge before noise and the corner slide-off thin it.
    static let capDepth: CGFloat = 9.5
    /// How far the drift hangs over the glass edge, before drips.
    static let overhang: CGFloat = 2
    /// Snow stops holding where the corner curve is steeper than this rise over run.
    static let holdSlope: CGFloat = 1.1
    /// Overall frost strength; scales its reach and alpha.
    static let frostAmount: CGFloat = 0.6
    /// Longest reach of one corner's frost.
    static let frostMaxReach: CGFloat = 150
    /// Frost growth when the dock first shows winter.
    static let frostCreepDuration: Double = 2.4
    /// Radius of the clear patch the pointer melts into the frost.
    static let meltRadius: CGFloat = 46
    /// Share of the mockup's densest snowfall.
    static let snowfall: CGFloat = 0.63
    /// Tallest band above the glass that flakes fall through. The panel's headroom can make it shorter.
    static let snowfallBand: CGFloat = 170
    /// Flakes fade in over this distance below the band's top, or over 60% of a shorter band.
    static let snowfallFadeIn: CGFloat = 50
    /// Flakes per square point at full snowfall (the mockup's 150 flakes over 1280 × 170).
    static let flakeDensity: CGFloat = 150 / (1280 * 170)
    /// Columns in each surface's height field.
    static let bins = 240
}
