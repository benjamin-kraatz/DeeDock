import SwiftUI

/// The panel's material and its open and close poses.
///
/// Liquid Glass in the rounded outline with a tint of the window background so text reads over any wallpaper, as the
/// Hub's glass does (`HubStyle.glassTintOpacity`); Reduce Transparency swaps it for that color at full opacity, with
/// one view structure either way so the content keeps its identity (and the field its focus) when the option changes.
///
/// Opening goes from 96.5 % scale, 6 pt up and transparent to rest; closing returns there. Under Reduce Motion only
/// the opacity changes. The timing is the caller's (`LookoutPanelMotion`).
struct LookoutPanelGlass: ViewModifier {
    let phase: LookoutPanelModel.Phase
    let reduceMotion: Bool
    let reduceTransparency: Bool

    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: LookoutPanelStyle.cornerRadius, style: .continuous)
        let resting = phase == .shown
        content
            .clipShape(shape)
            .background {
                shape.fill(Color(nsColor: .windowBackgroundColor).opacity(tintOpacity))
            }
            .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
            .overlay {
                shape.strokeBorder(LookoutPanelStyle(scheme).strongLine, lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.22), radius: 30, y: 18)
            .scaleEffect(resting || reduceMotion ? 1 : 0.965, anchor: .top)
            .offset(y: resting || reduceMotion ? 0 : -6)
            .opacity(resting ? 1 : 0)
    }

    private var tintOpacity: Double {
        reduceTransparency ? 1 : HubStyle.glassTintOpacity(dark: scheme == .dark, increaseContrast: false)
    }
}
