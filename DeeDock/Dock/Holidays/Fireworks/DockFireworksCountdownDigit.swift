import SwiftUI

/// One second of the midnight countdown: a white numeral with a warm glow, faded and scaled as
/// ``DockFireworksField/digit`` says. A numeral only, so it needs no localization.
struct DockFireworksCountdownDigit: View {
    let digit: DockFireworksField.Digit

    var body: some View {
        Text(verbatim: String(digit.value))
            .font(.system(size: 84, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
            // The mockup's 22 pt canvas shadow blur, which is about twice a SwiftUI radius.
            .shadow(color: Color(red: 1, green: 200 / 255, blue: 120 / 255).opacity(0.85), radius: 11)
            .fixedSize()
            .scaleEffect(digit.scale)
            .opacity(digit.opacity)
            .position(digit.center)
    }
}
