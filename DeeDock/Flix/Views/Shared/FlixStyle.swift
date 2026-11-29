import SwiftUI

/// Flix's shared measurements and colours, which Flix Pick's own style (`FlixPickStyle`) builds on.
///
/// Colours are semantic: they follow light and dark appearance and the accent colour. Metrics are
/// in points.
enum FlixStyle {
    // MARK: Metrics
    /// The glass surface's default corner (`FlixPanelGlass`).
    static let cornerRadius: CGFloat = 16
    static let rowRadius: CGFloat = 9
    static let iconSize: CGFloat = 36

    // MARK: Surfaces and lines
    static let hover = Color.primary.opacity(0.06)
    /// Hairlines between regions.
    static let line = Color.primary.opacity(0.08)
    static let accentSoft = Color.accentColor.opacity(0.2)
    /// The opaque colour behind the glass with Reduce Transparency.
    static let surface = Color(nsColor: .windowBackgroundColor)

    // MARK: Text
    /// The third text level (counts, hints). Stronger than the system's tertiary label, which is
    /// too faint at 10–11 points on glass.
    static let faint = Color.primary.opacity(0.42)
}

/// A half-point line between regions, stronger with Increase Contrast.
struct FlixHairline: View {
    enum Axis { case horizontal, vertical }
    var axis: Axis = .horizontal

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Rectangle()
            .fill(contrast == .increased ? Color.primary.opacity(0.4) : FlixStyle.line)
            .frame(width: axis == .vertical ? 0.5 : nil, height: axis == .horizontal ? 0.5 : nil)
            .accessibilityHidden(true)
    }
}
