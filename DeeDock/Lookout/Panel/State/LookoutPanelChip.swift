import Foundation

/// What "Search with This" (⌘↩) put in the search field: a clip or a file. The panel then searches with it rather
/// than with typed words, and never lists the item itself.
nonisolated enum LookoutPanelChip: Equatable, Sendable {
    case clip(ClipSummary)
    /// A file, with whether Lookout reads it as a picture (`LookoutPictureDrop.isPictureFile`).
    case file(HubFileItem, segmentID: Int64?, isPicture: Bool)

    /// The chip shows the picture and "Like this picture" rather than "≈ first line".
    var isPicture: Bool {
        switch self {
        case .clip(let clip): clip.kind == .picture
        case .file(_, _, let isPicture): isPicture
        }
    }

    /// Files are found with Lookout's similar search (`LookoutPictureSearch`: a picture, or a file's stored vector)
    /// rather than its content search with words (`LookoutSearch`, a text clip's own text). The one place that
    /// decides it: the panel starts that search (`searchDidChange`) and lists that search's results (`meaning`), so
    /// the two never disagree.
    var searchesFilesBySimilarity: Bool {
        switch self {
        case .clip(let clip): clip.kind == .picture
        case .file: true
        }
    }

    /// The row it came from, left out of the results.
    var itemID: LookoutPanelItemID {
        switch self {
        case .clip(let clip): .clip(clip.id)
        case .file(let item, _, _): .file(LookoutPanelItem.standardPath(item.url))
        }
    }

    /// The text after "≈ ": a text clip's first line, or a file's name.
    var firstLine: String {
        switch self {
        case .clip(let clip):
            let line = clip.preview.split(whereSeparator: \.isNewline).first.map(String.init) ?? clip.preview
            return line.trimmingCharacters(in: .whitespaces)
        case .file(let item, _, _):
            return item.name
        }
    }
}

/// A message at the bottom of the panel: what an action did, and for a deleted clip, Undo.
nonisolated struct LookoutPanelToast: Identifiable, Equatable, Sendable {
    let id = UUID()
    let message: String
    /// The deleted clip Undo brings back; nil for a toast without Undo.
    var undo: ClipID?

    /// How long a toast stays: Undo's window, a few seconds for a sentence that explains something, or a moment.
    var duration: Duration {
        if undo != nil { return ClipboardLimits.undoWindow }
        return message.count > 60 ? .seconds(4) : .milliseconds(1_800)
    }
}
