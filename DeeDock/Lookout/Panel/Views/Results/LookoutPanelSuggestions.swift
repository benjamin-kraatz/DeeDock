import SwiftUI

/// Example searches under an empty query (the mockup's `.sugg`): a word and a few questions, one in German, to show
/// that Lookout searches by meaning and in either language. A click searches with it.
struct LookoutPanelSuggestions: View {
    let run: (String) -> Void

    static let suggestions: [LocalizedStringResource] = [
        .lookoutPanelSuggestionAddress, .lookoutPanelSuggestionFlat, .lookoutPanelSuggestionLunch,
        .lookoutPanelSuggestionFlight, .lookoutPanelSuggestionCrash, .lookoutPanelSuggestionPassport,
    ]

    var body: some View {
        LookoutPanelFlowLayout(spacing: 6) {
            ForEach(Self.suggestions.indices, id: \.self) { index in
                let text = String(localized: Self.suggestions[index])
                LookoutPanelSuggestionChip(text: text) { run(text) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutPanelSuggestionsLabel))
    }
}

/// One example search (the mockup's `.sugg span`): quiet, brighter under the pointer.
private struct LookoutPanelSuggestionChip: View {
    let text: String
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: action) {
            Text(verbatim: text)
                .font(.system(size: 12))
                .foregroundStyle(hovered ? .primary : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(hovered ? style.chipHigh : style.chip, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
    }
}
