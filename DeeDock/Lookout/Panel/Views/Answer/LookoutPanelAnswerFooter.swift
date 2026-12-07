import SwiftUI

/// The card's last line (the mockup's `.afoot`): "✓ Quote found in source 1", then Copy and "Paste in TextEdit ⌥↩".
/// Both put in the bold value, or the whole answer when nothing is bold.
struct LookoutPanelAnswerFooter: View {
    /// The card's number of the source the quote was found in.
    let quoteSource: Int
    let frontAppName: String?
    let copy: () -> Void
    let paste: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // One line; on a narrow panel the buttons move under the check rather than wrapping their words.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                check
                Spacer(minLength: 8)
                buttons
            }
            VStack(alignment: .leading, spacing: 8) {
                check
                HStack(spacing: 6) { buttons }
            }
        }
        .padding(.top, 9)
    }

    private var check: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(Color(nsColor: .systemGreen))
                .accessibilityHidden(true)
            Text(.lookoutAnswerQuoteFound(quoteSource))
                .lineLimit(1)
        }
        .font(.system(size: 11))
        .foregroundStyle(.tertiary)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var buttons: some View {
        LookoutPanelAnswerButton(isPrimary: false, action: copy) {
            Text(.lookoutAnswerCopy)
        }
        LookoutPanelAnswerButton(isPrimary: true, action: paste) {
            if let frontAppName {
                Text(.lookoutAnswerPasteIn(frontAppName))
            } else {
                Text(.lookoutAnswerPaste)
            }
            Text(verbatim: "⌥↩")
                .font(.system(size: 10.5, design: .monospaced))
                .opacity(0.7)
                .accessibilityHidden(true)
        }
    }
}

/// A small button on the card (the mockup's `.abtn`): quiet, or filled with the accent color.
private struct LookoutPanelAnswerButton<Label: View>: View {
    let isPrimary: Bool
    let action: () -> Void
    @ViewBuilder let label: Label

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6) { label }
                .lineLimit(1)
                .fixedSize()
                .font(.system(size: 11.5))
                .foregroundStyle(isPrimary ? Color.white : Color.primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(background, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
    }

    private var background: Color {
        if isPrimary { return hovered ? Color.accentColor.opacity(0.88) : Color.accentColor }
        let style = LookoutPanelStyle(scheme)
        return hovered ? style.chipHover : style.chipHigh
    }
}
