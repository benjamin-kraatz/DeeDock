import SwiftUI

/// While the model reads (the mockup's `.reading`): two shimmering bars where the answer will be, and "Reading 5
/// results…". Under Reduce Motion the bars hold still.
struct LookoutPanelAnswerReading: View {
    let sourceCount: Int
    let reduceMotion: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                LookoutPanelShimmerBar(fraction: 0.92, reduceMotion: reduceMotion)
                LookoutPanelShimmerBar(fraction: 0.64, reduceMotion: reduceMotion)
            }
            .accessibilityHidden(true)
            Text(.lookoutAnswerReading(sourceCount))
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .padding(.top, 2)
        }
        .padding(.top, 9)
        .padding(.bottom, 6)
    }
}

/// A 10 pt bar `fraction` of the card wide, with a lighter band sweeping across it every 1.1 s (`@keyframes sheen`).
private struct LookoutPanelShimmerBar: View {
    let fraction: CGFloat
    let reduceMotion: Bool

    @Environment(\.colorScheme) private var scheme

    private static let period: TimeInterval = 1.1

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        Color.clear
            .frame(height: 10)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    TimelineView(.animation(paused: reduceMotion)) { context in
                        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                        if reduceMotion {
                            shape.fill(style.chip)
                        } else {
                            // The band's center moves from 1.5 to -1.5 (in bar widths) each period; the gradient
                            // spans two bar widths around it, so the bar shows chip → chipHigh → chip passing by.
                            let progress = context.date.timeIntervalSinceReferenceDate
                                .truncatingRemainder(dividingBy: Self.period) / Self.period
                            let center = 1.5 - 3 * progress
                            shape.fill(LinearGradient(colors: [style.chip, style.chipHigh, style.chip],
                                                      startPoint: UnitPoint(x: center - 1, y: 0.5),
                                                      endPoint: UnitPoint(x: center + 1, y: 0.5)))
                        }
                    }
                    .frame(width: proxy.size.width * fraction)
                }
            }
    }
}
