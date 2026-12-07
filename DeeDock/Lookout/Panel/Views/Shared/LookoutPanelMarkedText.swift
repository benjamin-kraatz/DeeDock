import SwiftUI

/// Text with the query's words marked as the mockup's `mark` does: a soft yellow behind them, the text keeping its own
/// color. Matching follows keyword search (`LookoutSnippet(text:terms:)`), so what's marked is what matched.
struct LookoutPanelMarkedText: View {
    let text: String
    let terms: [String]
    /// A Lookout snippet's own « » markers, used instead of `terms` when given.
    var marked: String?
    /// Plain words before the text, never marked ("Documents › Home · "). Part of the same text, so one line
    /// truncates once, at its end.
    var prefix = ""

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(attributed)
    }

    private var attributed: AttributedString {
        let snippet = marked.map { LookoutSnippet(marked: $0) } ?? LookoutSnippet(text: text, terms: terms)
        let highlight = LookoutTheme(scheme).mark
        var result = AttributedString(prefix)
        for run in snippet.runs {
            var piece = AttributedString(run.text)
            if run.isMatch { piece.backgroundColor = highlight }
            result += piece
        }
        return result
    }
}
