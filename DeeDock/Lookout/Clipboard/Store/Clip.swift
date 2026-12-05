import Foundation

/// A clip's identity in the clip store: its row ID. Stable for the clip's lifetime, never reused while the store
/// exists (SQLite `AUTOINCREMENT`).
typealias ClipID = Int64

/// What a clip holds.
nonisolated enum ClipKind: String, Sendable, CaseIterable, Codable {
    /// Copied text, links included.
    case text
    /// A copied picture, stored as PNG beside the store.
    case picture
    /// Copied files: their names, as text. The files themselves are never stored.
    case files
}

/// A clip as lists and search results show it: everything but the full text and OCR.
nonisolated struct ClipSummary: Identifiable, Equatable, Hashable, Sendable {
    let id: ClipID
    let kind: ClipKind
    /// The first few hundred characters of the text (or the file names, one per line); empty for a picture.
    let preview: String
    /// The first lines of the text read in a picture, for its row; nil when there is none (yet).
    let ocrPreview: String?
    let source: ClipboardSource
    /// The last time it was copied (a repeated copy moves it to the top).
    let copiedAt: Date
    /// The first time it was copied.
    let firstCopiedAt: Date
    let isPinned: Bool
    /// A text clip's length when it was copied, in UTF-16 units (`ClipboardPayload.text`); the file count for
    /// files; 0 for a picture.
    let length: Int
    /// The text was longer than `ClipboardLimits.maximumTextCharacters` and was cut.
    let isTruncated: Bool
    /// The stored picture's pixel size; nil for text and files.
    let pixelSize: PixelSize?
    /// The stored picture (PNG, at most `ClipboardLimits.maximumStoredPictureSide` on its long side).
    let pictureURL: URL?
    /// Its thumbnail (PNG, `ClipboardLimits.thumbnailSide` on its long side).
    let thumbnailURL: URL?
    /// It has a meaning vector, so meaning search can find it.
    let hasVector: Bool

    struct PixelSize: Equatable, Hashable, Sendable {
        let width: Int
        let height: Int
    }
}

/// A clip with all it holds, for the preview pane, copying it back, and answers.
nonisolated struct ClipDetail: Equatable, Sendable {
    let summary: ClipSummary
    /// The stored text (cut at `ClipboardLimits.maximumTextCharacters`), or the file names one per line; empty for a
    /// picture.
    let text: String
    /// The text read in a picture; nil for text, and for a picture before it was read or when it had none.
    let ocrText: String?

    var id: ClipID { summary.id }
}
