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

/// Lays chips out in rows, wrapping to the next row when one doesn't fit.
private struct LookoutPanelFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
