import Foundation

/// The bounds of Lookout's Clipboard in one place: how often the pasteboard is checked, how much of a copy is kept,
/// and how long work waits.
nonisolated enum ClipboardLimits {
    /// How often `changeCount` is compared while capture runs. AppKit posts no notification when the pasteboard
    /// changes; the timer gets half of this as tolerance, so the system can coalesce it with other wake-ups.
    static let pollInterval: TimeInterval = 0.5

    /// Text longer than this many characters is cut before it's stored (about 100 KB of plain text).
    static let maximumTextCharacters = 100_000
    /// The part of a text clip that is embedded. The model reads at most 512 tokens (`LookoutQueryServing`); this is
    /// comfortably more than that, so the service does the cutting.
    static let embeddedTextCharacters = 2_400
    /// A copy of more files keeps the first names only.
    static let maximumFileNames = 50

    /// Picture data larger than this is skipped rather than decoded.
    static let maximumPictureInputBytes = 64 << 20
    /// Pictures with more pixels than this are skipped before ImageIO allocates a full frame (decompression bombs).
    static let maximumPicturePixels = 25_000_000
    /// Stored pictures are scaled so their long side fits this many pixels.
    static let maximumStoredPictureSide = 2_048
    /// Thumbnails' long side, in pixels: sharp at 2× in the panel's rows.
    static let thumbnailSide = 256

    /// How long a deleted clip can be brought back (the panel's Undo toast).
    static let undoWindow: Duration = .seconds(5)
    /// Retention is checked this often while Clipboard is on, besides at launch and when the choice changes.
    static let sweepInterval: Duration = .seconds(3_600)
    /// New clips are processed (OCR, embedding) this long after the last copy, so a burst of copies is one batch and
    /// the query service launches once for it.
    static let processingDelay: Duration = .seconds(2)
    /// After the query encoder failed, embedding waits this long before it tries again (unless the model arrives
    /// first).
    static let embeddingRetryDelay: Duration = .seconds(600)
    /// How many clips `LookoutClipboard.recent` holds for the panel's empty state and lists.
    static let recentLimit = 50
}
