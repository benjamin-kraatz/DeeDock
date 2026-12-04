import SwiftUI

/// The fireworks over one whole display, drawn in its ``DockFireworksPanel``.
///
/// Frames run only while ``DockFireworksScene/isRunning``, capped at 60 per second: the mockup
/// adds one trail point per frame and its trail lengths were approved at that rate.
struct DockFireworksView: View {
    let scene: DockFireworksScene

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !scene.isRunning)) { timeline in
            let field = scene.advance(to: timeline.date)
            DockFireworksFrame(field: field)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One still frame of fireworks: the Canvas and, during the countdown, its digit.
struct DockFireworksFrame: View {
    let field: DockFireworksField

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in DockFireworksRenderer(field: field).draw(in: &context) }
            if let digit = field.digit {
                DockFireworksCountdownDigit(digit: digit)
            }
        }
    }
}

#if DEBUG
extension DockFireworksField {
    /// A deterministic field a moment after `rockets` bursts, for previews.
    static func preview(size: CGSize, seed: UInt64, rockets: [(CGFloat, DockHolidayTint)], seconds: CGFloat) -> Self {
        var field = DockFireworksField(size: size, seed: seed)
        for (x, tint) in rockets {
            field.fire(from: CGPoint(x: x, y: size.height - 60), tint: tint, apexY: 160)
        }
        var elapsed: CGFloat = 0
        while elapsed < seconds {
            field.step(1.0 / 60)
            elapsed += 1.0 / 60
        }
        return field
    }

    /// A deterministic countdown started `elapsed` seconds after 23:59:50 and run for `frames`
    /// sixtieths of a second, for previews.
    static func previewCountdown(size: CGSize, elapsed: CGFloat, frames: Int = 12) -> Self {
        var field = DockFireworksField(size: size, seed: 0x2027)
        field.startCountdown(glass: CGRect(x: size.width / 2 - 200, y: size.height - 80, width: 400, height: 64),
                             tiles: [], yearPoints: DockFireworksYearGlyphs.points(for: "2027"), elapsed: elapsed,
                             motion: true)
        for _ in 0..<frames { field.step(1.0 / 60) }
        return field
    }
}

#Preview("Bursts, frozen") {
    let size = CGSize(width: 900, height: 560)
    let field = DockFireworksField.preview(size: size, seed: 0xF1_2E_3A, rockets: [
        (260, .rgb(1, 0.42, 0.36)), (450, .rainbow), (640, .gold),
    ], seconds: 1.75)
    DockFireworksFrame(field: field)
        .frame(width: size.width, height: size.height)
        .background(Color(red: 0.03, green: 0.04, blue: 0.1))
}

#Preview("Countdown digit, frozen") {
    let size = CGSize(width: 900, height: 560)
    DockFireworksFrame(field: .previewCountdown(size: size, elapsed: 7.05))
        .frame(width: size.width, height: size.height)
        .background(Color(red: 0.03, green: 0.04, blue: 0.1))
}

#Preview("Year in sparks, frozen") {
    let size = CGSize(width: 900, height: 560)
    DockFireworksFrame(field: .previewCountdown(size: size, elapsed: 11.29, frames: 90))
        .frame(width: size.width, height: size.height)
        .background(Color(red: 0.03, green: 0.04, blue: 0.1))
}
#endif
