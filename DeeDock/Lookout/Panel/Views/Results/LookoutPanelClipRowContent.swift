import SwiftUI

/// A clip row's content (the mockup's clip `.row`): the picture or the clip's icon, its first line with the matched
/// words marked (monospaced for code), what it is and where it came from with its tags, and when it was copied.
struct LookoutPanelClipRowContent: View {
    let clip: ClipSummary
    let match: ClipMatch?
    let terms: [String]
    /// It's being read or embedded right now: "Adding…".
    let isAdding: Bool
    let reduceMotion: Bool

    var body: some View {
        // One HStack of its own: `.equatable()` wraps this view, and a wrapped view with several children would
        // lay them out in a column instead of along the row.
        HStack(spacing: 11) {
            Group {
                if clip.kind == .picture {
                    LookoutPanelClipPicture(url: clip.thumbnailURL)
                        .frame(width: 44, height: 32)
                } else {
                    LookoutPanelClipIcon(clip: clip)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                LookoutPanelMarkedText(text: LookoutPanelClipText.title(clip), terms: terms)
                    .font(isCode ? .system(size: 12, design: .monospaced) : .system(size: 13))
                    .lineLimit(1)
                    .truncationMode(.tail)
                // The tags keep their size; on a narrow panel they give way so "Text · Maps" stays readable.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        detail.fixedSize()
                        tags
                    }
                    HStack(spacing: 6) {
                        detail
                        if clip.isPinned { LookoutPanelTag(kind: .pinned) }
                        if isAdding { LookoutPanelTag(kind: .adding, reduceMotion: reduceMotion) }
                    }
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: LookoutPanelClipText.when(clip.copiedAt))
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .frame(minWidth: 70, alignment: .trailing)
        }
    }

    private var detail: some View {
        Text(verbatim: LookoutPanelClipText.detail(clip))
            .lineLimit(1)
            .truncationMode(.tail)
    }

    @ViewBuilder private var tags: some View {
        if match == .meaning || match == .both { LookoutPanelTag(kind: .meaning) }
        if match == .words || match == .both { LookoutPanelTag(kind: .words) }
        if clip.isPinned { LookoutPanelTag(kind: .pinned) }
        if isAdding { LookoutPanelTag(kind: .adding, reduceMotion: reduceMotion) }
    }

    private var isCode: Bool { clip.kind == .text && LookoutPanelClipText.looksLikeCode(clip.preview) }
}

/// Equal when it would draw the same, so a row's content isn't drawn again when only the selection or the hover
/// moved (`.equatable()` in `LookoutPanelSectionView`): the title's marks, the regular expressions in `isCode` and
/// `ViewThatFits`' second layout are the costly parts of a row.
extension LookoutPanelClipRowContent: Equatable {
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.clip == rhs.clip && lhs.match == rhs.match && lhs.terms == rhs.terms && lhs.isAdding == rhs.isAdding
            && lhs.reduceMotion == rhs.reduceMotion
    }
}
