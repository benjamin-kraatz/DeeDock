import SwiftUI

/// Flix Pick's surface: native Liquid Glass tinted with the window background colour, as the Hub
/// draws its glass, with a hairline rim and soft shadow (Flix Pick passes its own corner and shadow).
///
/// The tint keeps rows readable over any wallpaper; Increase Contrast strengthens it and the rim.
/// Reduce Transparency raises the tint to a solid fill and sets the glass to `.identity`. Both
/// cases keep one view structure, so switching the option with the rail open never rebuilds the
/// content (which would drop hover and scroll position).
struct FlixPanelGlass: ViewModifier {
    /// The transparent margin the window keeps around the body on every side, so the drawn shadow
    /// is never clipped. The shadow's mask uses the same margin.
    nonisolated static let shadowMargin: CGFloat = 30


    /// The far shadow's blur radius and drop, in points.
    struct Shadow {
        var radius: CGFloat = 22
        var y: CGFloat = 10
    }

    let reduceTransparency: Bool
    let increaseContrast: Bool
    var radius: CGFloat = FlixStyle.cornerRadius
    var shadow = Shadow()

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background { shape.fill(FlixStyle.surface.opacity(fillOpacity)) }
            .clipShape(shape)
            .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
            .overlay {
                shape.strokeBorder(Color.primary.opacity(increaseContrast ? 0.5 : colorScheme == .dark ? 0.15 : 0.12),
                                   lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .background { FlixPanelShadow(shape: shape, shadow: shadow) }
    }

    private var fillOpacity: Double {
        if reduceTransparency { return 1 }
        return HubStyle.glassTintOpacity(dark: colorScheme == .dark, increaseContrast: increaseContrast)
    }
}

/// The panel's shadow, drawn only outside its outline so it never darkens the glass from behind.
private struct FlixPanelShadow: View {
    let shape: RoundedRectangle
    let shadow: FlixPanelGlass.Shadow

    var body: some View {
        shape.fill(.black)
            .shadow(color: .black.opacity(0.3), radius: shadow.radius, y: shadow.y)
            .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
            .mask {
                // Everything but the panel's own outline. The margin matches the window's.
                Rectangle()
                    .padding(-FlixPanelGlass.shadowMargin)
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
