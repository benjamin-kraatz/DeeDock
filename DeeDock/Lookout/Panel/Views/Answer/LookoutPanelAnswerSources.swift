import SwiftUI

/// The answer's sources as numbered chips (the mockup's `.srcs`): a clip's first line and its app, a file's name. A
/// click selects the row in the list.
struct LookoutPanelAnswerSources: View {
    let sources: [LookoutPanelAnswerSource]
    let select: (LookoutPanelItemID) -> Void

    var body: some View {
        LookoutPanelFlowLayout(spacing: 6) {
            ForEach(sources.indices, id: \.self) { index in
                LookoutPanelAnswerSourceChip(number: index + 1, source: sources[index]) {
                    select(sources[index].id)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// One source chip (the mockup's `.src`): the number in a soft square (Clipboard's violet for a clip, Lookout's cyan
/// for a file) and the title, cut at 260 pt.
struct LookoutPanelAnswerSourceChip: View {
    let number: Int
    let source: LookoutPanelAnswerSource
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let theme = LookoutTheme(scheme)
        let isClip = if case .clip = source.kind { true } else { false }
        Button(action: action) {
            HStack(spacing: 6) {
                Text(verbatim: "\(number)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isClip ? style.clip : theme.accent)
                    .frame(width: 16, height: 16)
                    .background(isClip ? style.clipSoft : theme.accentSoft,
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                title
                    .font(.system(size: 11.5))
                    .foregroundStyle(hovered ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.leading, 4)
            .padding(.trailing, 9)
            .padding(.vertical, 3)
            .background(hovered ? style.chipHigh : style.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.lookoutPanelPress)
        .frame(maxWidth: 260, alignment: .leading)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
        .accessibilityLabel(Text(.lookoutAnswerSourceLabel(number, plainTitle)))
    }

    /// "Lindenstraße 14 · clip from Maps", or a file's name.
    private var title: Text {
        if case .clip = source.kind, let app = source.appName {
            return Text(.lookoutAnswerSourceClip(source.title, app))
        }
        return Text(verbatim: source.title)
    }

    /// The same for VoiceOver, looked up in the card's language.
    @Environment(\.locale) private var locale

    private var plainTitle: String {
        guard case .clip = source.kind, let app = source.appName else { return source.title }
        var resource = LocalizedStringResource.lookoutAnswerSourceClip(source.title, app)
        resource.locale = locale
        return String(localized: resource)
    }
}
