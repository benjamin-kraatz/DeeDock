import SwiftUI

/// Example searches under an empty query (the mockup's `.sugg`): a word and a few questions, one in German, to show
/// that Lookout searches by meaning and in either language. A click searches with it.
struct LookoutPanelSuggestions: View {
    let run: (String) -> Void

    @Environment(\.colorScheme) private var scheme

    static let suggestions: [LocalizedStringResource] = [
        .lookoutPanelSuggestionAddress, .lookoutPanelSuggestionFlat, .lookoutPanelSuggestionLunch,
        .lookoutPanelSuggestionFlight, .lookoutPanelSuggestionCrash, .lookoutPanelSuggestionPassport,
    ]

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        LookoutPanelFlowLayout(spacing: 6) {
            ForEach(Self.suggestions.indices, id: \.self) { index in
                let text = String(localized: Self.suggestions[index])
                Button { run(text) } label: {
                    Text(verbatim: text)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(style.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutPanelSuggestionsLabel))
    }
}
