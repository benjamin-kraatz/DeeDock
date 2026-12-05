import SwiftUI

/// The preview's first line (the mockup's `.pvhead`): what it is in its color, then where it's from, and when.
struct LookoutPanelPreviewHeader: View {
    let kind: Text
    let color: Color
    let detail: String
    var when: String?

    var body: some View {
        HStack(spacing: 8) {
            kind.fontWeight(.semibold).foregroundStyle(color)
            Text(verbatim: "·")
            Text(verbatim: detail).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 4)
            if let when { Text(verbatim: when).lineLimit(1) }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.tertiary)
        .accessibilityElement(children: .combine)
    }
}

/// "Copied from · Length · Kept" as a two-column list (the mockup's `.kv`).
struct LookoutPanelDetailList: View {
    let rows: [(title: Text, value: String)]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            ForEach(rows.indices, id: \.self) { index in
                GridRow {
                    rows[index].title.foregroundStyle(.tertiary)
                    Text(verbatim: rows[index].value)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: 12))
    }
}

/// Why a result matched: "Similar meaning", "Same words" (the mockup's `.why`).
struct LookoutPanelWhyTags: View {
    let meaning: Bool
    let words: Bool

    var body: some View {
        if meaning || words {
            HStack(spacing: 5) {
                if meaning { LookoutPanelWhyTag(kind: .meaning) }
                if words { LookoutPanelWhyTag(kind: .words) }
            }
        }
    }
}

private struct LookoutPanelWhyTag: View {
    let kind: LookoutPanelTag.Kind

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = LookoutTheme(scheme)
        Text(kind == .meaning ? .lookoutPanelWhyMeaning : .lookoutPanelWhyWords)
            .font(.system(size: 10))
            .foregroundStyle(kind == .meaning ? theme.accent : theme.markText)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(kind == .meaning ? theme.accentSoft : theme.mark,
                        in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

/// A block of smaller text under a title, as the mockup's `.ocr` ("Text in picture", a file's excerpt).
struct LookoutPanelCaptionBlock: View {
    var title: LocalizedStringResource?
    let text: String
    let terms: [String]
    var marked: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title {
                Text(title).fontWeight(.semibold).foregroundStyle(.tertiary)
            }
            LookoutPanelMarkedText(text: text, terms: terms, marked: marked)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .font(.system(size: 11.5))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
