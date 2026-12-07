import SwiftUI

/// The panel's material and its open and close poses.
///
/// Liquid Glass in the rounded outline with a tint of the window background so text reads over any wallpaper, as the
/// Hub's glass does (`HubStyle.glassTintOpacity`, stronger under Increase Contrast); Reduce Transparency swaps it for
/// that color at full opacity, with one view structure either way so the content keeps its identity (and the field its
/// focus) when the option changes.
///
/// Around the glass: a hairline inside its edge, a darker one just outside, and the shadow (`LookoutPanelShadow`).
///
/// Opening goes from 96.5 % scale, 6 pt up and transparent to rest; closing returns there. Under Reduce Motion only
/// the opacity changes. The timing is the caller's (`LookoutPanelMotion`).
struct LookoutPanelGlass: ViewModifier {
    let phase: LookoutPanelModel.Phase
    let reduceMotion: Bool
    let reduceTransparency: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: LookoutPanelStyle.cornerRadius, style: .continuous)
        let style = LookoutPanelStyle(scheme)
        let resting = phase == .shown
        content
            .clipShape(shape)
            .background {
                shape.fill(Color(nsColor: .windowBackgroundColor).opacity(tintOpacity))
            }
            .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
            .overlay {
                shape.strokeBorder(increasedContrast ? Color.primary.opacity(0.5) : style.strongLine, lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .background {
                // Half a point outside the glass, so the two hairlines sit side by side.
                shape.inset(by: -0.5).strokeBorder(style.outerLine, lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .background { LookoutPanelShadow(shape: shape) }
            .scaleEffect(resting || reduceMotion ? 1 : 0.965, anchor: .top)
            .offset(y: resting || reduceMotion ? 0 : -6)
            .opacity(resting ? 1 : 0)
    }

    private var increasedContrast: Bool { contrast == .increased }

    private var tintOpacity: Double {
        reduceTransparency ? 1 : HubStyle.glassTintOpacity(dark: scheme == .dark, increaseContrast: increasedContrast)
    }
}

/// The panel's shadow (the mockup's `0 30px 90px var(--shadow)`): a wide soft one for depth and a tight one that
/// grounds the edge.
///
/// It's drawn only outside the panel's outline. The glass is translucent, so a shadow behind it would show through
/// and darken it. Both shadows must stay inside the window's transparent margin
/// (`LookoutPanelGeometry.shadowMargin`), or the window's edge cuts them.
private struct LookoutPanelShadow: View {
    let shape: RoundedRectangle

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        shape.fill(.black)
            .shadow(color: style.shadow, radius: 36, y: 22)
            .shadow(color: .black.opacity(scheme == .dark ? 0.22 : 0.1), radius: 5, y: 2)
            .mask {
                // Everything in the window but the panel's own outline.
                Rectangle()
                    .padding(-LookoutPanelGeometry.shadowMargin)
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
