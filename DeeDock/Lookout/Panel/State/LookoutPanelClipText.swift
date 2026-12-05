import Foundation

/// The words the panel shows for a clip: its row's title and detail line, when it was copied, and what VoiceOver
/// reads. App names come from macOS and are never translated.
nonisolated enum LookoutPanelClipText {
    /// The row's title: a text clip's first line, the text read in a picture, or "Picture from Safari".
    static func title(_ clip: ClipSummary) -> String {
        switch clip.kind {
        case .text, .files:
            return firstLine(clip.preview)
        case .picture:
            if let ocr = clip.ocrPreview, !ocr.isEmpty { return firstLine(ocr) }
            if let app = clip.source.name { return String(localized: .lookoutPanelPictureFrom(app)) }
            return String(localized: .lookoutPanelPicture)
        }
    }

    /// The first non-empty line, trimmed.
    static func firstLine(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }
        return (line.map(String.init) ?? text).trimmingCharacters(in: .whitespaces)
    }

    /// What it is: "Text", "Link", "Picture · 1440 × 900", "3 files".
    static func kind(_ clip: ClipSummary) -> String {
        switch clip.kind {
        case .text:
            return isLink(clip.preview) ? String(localized: .lookoutPanelClipLink) : String(localized: .lookoutPanelClipText)
        case .files:
            return String(localized: .lookoutPanelClipFiles(clip.length))
        case .picture:
            guard let size = clip.pixelSize else { return String(localized: .lookoutPanelPicture) }
            // Pixel sizes read as plain digits ("1440 × 900"), as Finder shows them, not grouped like amounts.
            return String(localized: .lookoutPanelClipPicture(String(size.width), String(size.height)))
        }
    }

    /// The app it was copied from, or "Unknown app".
    static func source(_ clip: ClipSummary) -> String {
        clip.source.name ?? String(localized: .lookoutPanelUnknownApp)
    }

    /// The row's detail line: "Text · Maps".
    static func detail(_ clip: ClipSummary) -> String {
        "\(kind(clip)) · \(source(clip))"
    }

    /// "3 days ago", "yesterday", "now".
    static func when(_ date: Date, now: Date = .now) -> String {
        date.formatted(.relative(presentation: .named, unitsStyle: .wide))
    }

    /// The row's VoiceOver label: "Text clip from Maps, 3 days ago: Lindenstraße 14".
    static func accessibilityLabel(_ clip: ClipSummary) -> String {
        let app = source(clip), when = when(clip.copiedAt), title = title(clip)
        return switch clip.kind {
        case .text: String(localized: .lookoutPanelClipAccessibilityText(app, when, title))
        case .picture: String(localized: .lookoutPanelClipAccessibilityPicture(app, when, title))
        case .files: String(localized: .lookoutPanelClipAccessibilityFiles(app, when, title))
        }
    }

    /// One line that is a web or mail link.
    static func isLink(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: \.isWhitespace), let url = URL(string: trimmed), let scheme = url.scheme else {
            return false
        }
        return ["http", "https", "mailto"].contains(scheme.lowercased())
    }

    /// Code-looking text shows in a monospaced font: braces, semicolons or `let`/`func` at the start of a line, or
    /// a compiler's "file.swift:212".
    static func looksLikeCode(_ text: String) -> Bool {
        let sample = text.prefix(400)
        if sample.range(of: #"\.(swift|js|ts|py|rb|go|rs|java|kt|c|cpp|h|m):\d+"#, options: .regularExpression) != nil {
            return true
        }
        if sample.range(of: #"(?m)^\s*(let|var|func|static|import|def|class|const|return)\b"#,
                        options: .regularExpression) != nil { return true }
        return sample.filter { "{};".contains($0) }.count >= 3
    }
}
