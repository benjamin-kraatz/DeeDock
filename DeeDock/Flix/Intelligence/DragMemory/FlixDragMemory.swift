import Foundation

/// What Flix learned on this Mac: which kinds of file Flix Files' panel saw dropped on which app,
/// and what Flix Pick saw picked in other apps' pickers. Plain counts, persisted in `memory.json`;
/// Settings' **Forget** empties it.
///
/// A `memory.json` Flix Files wrote also holds its open counts and tips; those keys are ignored
/// when decoding and dropped at the next save. Pure value type: the provider
/// (`FlixDragMemoryProvider`) owns it and saves it.
nonisolated struct FlixDragMemory: Codable, Equatable, Sendable {
    /// Drops by file kind (``kindClass(of:)``), then by destination app (bundle identifier). Only
    /// Flix Files' panel added to them; Flix Pick reads them.
    var drops: [String: [String: Int]] = [:]
    /// Flix Pick: what was picked in other apps' Open and Save pickers. Optional so a `memory.json`
    /// written before Flix Pick still decodes (synthesized decoding skips a missing optional).
    var picks: FlixPickMemory?

    init() {}

    /// The kind of file drag memory counts by: "pdf", "image", "spreadsheet", and so on.
    static func kindClass(of item: FlixItem) -> String {
        let ext = item.path.map { ($0 as NSString).pathExtension.lowercased() } ?? ""
        switch item.kind {
        case .image, .screenshot: return "image"
        case .folder: return "folder"
        case .app: return "app"
        case .link: return "link"
        case .document, .other:
            if ext == "pdf" { return "pdf" }
            if ["xlsx", "xls", "numbers", "csv", "ods"].contains(ext) { return "spreadsheet" }
            if ["key", "pptx", "ppt", "odp"].contains(ext) { return "presentation" }
            if ["zip", "dmg", "gz", "tar", "7z", "rar"].contains(ext) { return "archive" }
            return item.kind == .document ? "document" : "file"
        }
    }
}
