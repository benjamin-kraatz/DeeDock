import SwiftUI

/// Liquid Glass behind one header control: the tab switcher, the search field, or the button beside it.
///
/// These controls are the only glass in the Hub. The window under them is solid, so each piece samples
/// a small, still area of the Hub itself instead of everything behind the window. Reduce Transparency
/// draws the mockup's flat chip and hairline instead.
///
/// Use it as a `background`. The control stays outside the glass, so switching between the two looks
/// never rebuilds it (which would drop the search field's focus).
struct HubHeaderGlass<S: InsettableShape>: View {
    let shape: S
    let reduceTransparency: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if reduceTransparency {
            shape.fill(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.05))
                .overlay {
                    shape.strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.075), lineWidth: 0.5)
                }
        } else {
            Color.clear.glassEffect(.regular, in: shape)
        }
    }
}
