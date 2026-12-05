import SwiftUI

/// The keys for the selected row along the panel's bottom edge (the mockup's `.hints`), and Esc at the end: "Back"
/// while a chip is in the field, else "Close".
///
/// When they don't all fit (a narrow panel, a long app name in "Paste in …", German), the last ones are left out
/// rather than squeezed: the preview pane lists every action with its key anyway.
struct LookoutPanelHintsBar: View {
    let selection: LookoutPanelItem?
    let frontAppName: String?
    let hasChip: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let hints = self.hints
        ViewThatFits(in: .horizontal) {
            ForEach((0...hints.count).reversed(), id: \.self) { count in
                row(hints.prefix(count))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: LookoutPanelStyle.hintsBarHeight)
        .overlay(alignment: .top) { Rectangle().fill(LookoutPanelStyle(scheme).line).frame(height: 0.5) }
        .accessibilityElement(children: .combine)
    }

    private func row(_ hints: ArraySlice<(key: String, title: Text)>) -> some View {
        HStack(spacing: 16) {
            ForEach(Array(hints.enumerated()), id: \.offset) { _, hint in
                LookoutPanelHint(key: hint.key, title: hint.title)
            }
            Spacer(minLength: 0)
            LookoutPanelHint(key: "esc", title: Text(hasChip ? .lookoutPanelHintBack : .lookoutPanelHintClose))
        }
    }

    private var hints: [(key: String, title: Text)] {
        switch selection {
        case nil:
            return []
        case .clip(let clip, _)?:
            return [("↩", pasteTitle), ("⌘C", Text(.lookoutPanelCopy)), ("⌘↩", Text(.lookoutPanelHintSearchWith)),
                    ("⌘P", Text(clip.isPinned ? .lookoutPanelUnpin : .lookoutPanelPin)),
                    ("⌘⌫", Text(.lookoutPanelDelete))]
        case .name?, .lookout?:
            return [("↩", Text(.lookoutPanelOpen)), ("⌘R", Text(.lookoutPanelShowInFinder)),
                    ("⌘↩", Text(.lookoutPanelHintFindSimilar))]
        }
    }

    private var pasteTitle: Text {
        frontAppName.map { Text(.lookoutPanelPasteIn($0)) } ?? Text(.lookoutPanelPaste)
    }
}

/// One hint: the key in a monospaced face, then what it does.
private struct LookoutPanelHint: View {
    let key: String
    let title: Text

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: key)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
            title
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
        }
        .lineLimit(1)
        .fixedSize()
    }
}
