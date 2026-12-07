import SwiftUI

/// The answer's words (the mockup's `.at`): plain and **bold** runs, then the source numbers as small raised links
/// that select their row. While the answer arrives a blinking block cursor follows the words and the numbers wait.
struct LookoutPanelAnswerBody: View {
    let text: LookoutAnswerText
    /// How many sources to number after the words; 0 while streaming.
    let sourceCount: Int
    let isStreaming: Bool
    /// A source number was clicked (1-based, the card's numbering).
    let select: (Int) -> Void

    @Environment(\.colorScheme) private var scheme

    /// The scheme of the numbers' links; only this view opens them.
    private static let linkScheme = "dokk-lookout-answer"

    var body: some View {
        Group {
            if isStreaming {
                // The cursor blinks with steps, like `animation: blink .8s steps(1)`.
                TimelineView(.periodic(from: .now, by: 0.4)) { context in
                    let on = Int(context.date.timeIntervalSinceReferenceDate / 0.4).isMultiple(of: 2)
                    Text(attributed(cursor: on))
                }
            } else {
                Text(attributed(cursor: nil))
            }
        }
        // New words show at once; only the card's height animates (`LookoutPanelAnswerMotion.layout`). A fading or
        // morphing text on every update would blur the words as they arrive.
        .contentTransition(.identity)
        .font(.system(size: 15.5))
        .lineSpacing(3)
        .foregroundStyle(.primary)
        .tint(LookoutPanelStyle(scheme).clip)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        .padding(.top, 7)
        .padding(.bottom, 9)
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == Self.linkScheme, let number = Int(url.lastPathComponent) else { return .systemAction }
            select(number)
            return .handled
        })
    }

    /// The runs, the numbers and, while streaming, the cursor (shown or hidden).
    private func attributed(cursor: Bool?) -> AttributedString {
        let style = LookoutPanelStyle(scheme)
        var string = AttributedString()
        for run in text.runs {
            var part = AttributedString(run.text)
            if run.isBold { part.font = .system(size: 15.5, weight: .semibold) }
            string += part
        }
        if sourceCount > 0 {
            for number in 1...sourceCount {
                var gap = AttributedString("\u{2009}")
                gap.font = .system(size: 10)
                var mark = AttributedString("\(number)")
                mark.font = .system(size: 10, weight: .semibold)
                mark.baselineOffset = 6
                mark.foregroundColor = style.clip
                mark.link = URL(string: "\(Self.linkScheme)://source/\(number)")
                string += gap + mark
            }
        }
        if let cursor {
            var block = AttributedString("\u{2009}▋")
            block.foregroundColor = cursor ? style.clip : .clear
            string += block
        }
        return string
    }
}
