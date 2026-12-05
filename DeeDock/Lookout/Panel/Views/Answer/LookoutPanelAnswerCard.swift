import SwiftUI

/// The answer card (the mockup's `.ans`): "Answer" with the on-this-Mac note, then the shimmer while the model reads,
/// the words as they arrive, or the checked answer with its numbered sources, the quote check, Copy and "Paste in …".
struct LookoutPanelAnswerCard: View {
    let phase: LookoutPanelAnswerPhase
    let frontAppName: String?
    let reduceMotion: Bool
    /// Selects a source's row in the list.
    let select: (LookoutPanelItemID) -> Void
    let copy: () -> Void
    let paste: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            LookoutPanelAnswerHeader()
            content
                .transition(.opacity)
        }
        .animation(LookoutPanelAnswerMotion.content(reduceMotion: reduceMotion), value: isAnswered)
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 10, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // `linear-gradient(135deg, var(--clipSoft), var(--lookSoft) 70%), var(--card2)`
            shape.fill(LinearGradient(stops: [
                .init(color: style.clipSoft, location: 0),
                .init(color: LookoutTheme(scheme).accentSoft, location: 0.7),
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
            .background(style.card, in: shape)
        }
        .overlay { shape.strokeBorder(style.strongLine, lineWidth: 0.5) }
        .padding(EdgeInsets(top: 8, leading: 6, bottom: 4, trailing: 6))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutAnswerTitle))
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .reading(let count):
            LookoutPanelAnswerReading(sourceCount: count, reduceMotion: reduceMotion)
        case .streaming(let text):
            LookoutPanelAnswerBody(text: text, sourceCount: 0, isStreaming: true, select: { _ in })
        case .answered(let answer):
            VStack(alignment: .leading, spacing: 0) {
                LookoutPanelAnswerBody(text: answer.text, sourceCount: answer.sources.count, isStreaming: false) { number in
                    guard answer.sources.indices.contains(number - 1) else { return }
                    select(answer.sources[number - 1].id)
                }
                LookoutPanelAnswerSources(sources: answer.sources, select: select)
                LookoutPanelAnswerFooter(quoteSource: answer.quoteSource, frontAppName: frontAppName, copy: copy,
                                         paste: paste)
            }
        case .idle, .noAnswer, .unavailable:
            EmptyView()
        }
    }

    private var isAnswered: Bool { phase.answer != nil }
}

/// "✦ Answer" and, at the trailing edge, "🔒 On this Mac" (the mockup's `.ah`).
struct LookoutPanelAnswerHeader: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "sparkle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(LookoutPanelStyle(scheme).clip)
                .accessibilityHidden(true)
            Text(.lookoutAnswerTitle)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                Image(systemName: "lock")
                    .font(.system(size: 9.5, weight: .medium))
                    .accessibilityHidden(true)
                Text(.lookoutAnswerOnThisMac)
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.tertiary)
            .accessibilityElement(children: .combine)
        }
    }
}
