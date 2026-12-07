import Foundation
import UniformTypeIdentifiers

/// A row's identity in the Lookout panel, stable while results refine (keyword-only, then with meaning), so the
/// selection stays on the same clip or file.
nonisolated enum LookoutPanelItemID: Hashable, Sendable {
    case clip(ClipID)
    /// A file, by its path as a file URL's `path` spells it (`LookoutPanelItem.filePath`).
    case file(String)
}

/// One row of the Lookout panel's list: a clip, a file Spotlight found by its name, or a file Lookout found by what's
/// inside.
nonisolated enum LookoutPanelItem: Identifiable, Equatable, Sendable {
    /// A clip. `match` says why it qualified; nil in "Recent clips", where nothing was searched.
    case clip(ClipSummary, match: ClipMatch?)
    /// A Spotlight name result.
    case name(HubFileItem)
    /// A Lookout content hit.
    case lookout(LookoutHit)

    var id: LookoutPanelItemID {
        switch self {
        case .clip(let clip, _): .clip(clip.id)
        case .name, .lookout: .file(filePath ?? "")
        }
    }

    var clip: ClipSummary? {
        if case .clip(let clip, _) = self { return clip }
        return nil
    }

    /// The file a file row stands for; nil for a clip.
    var fileItem: HubFileItem? {
        switch self {
        case .clip: nil
        case .name(let item): item
        case .lookout(let hit): hit.fileItem
        }
    }

    /// The file's path, standardized so a name result and a Lookout hit for the same file agree; nil for a clip.
    ///
    /// Read for every row whenever the list is compared or drawn (it's the row's `id`), so a Lookout hit's path is
    /// standardized from its own path, without building its `HubFileItem`: that looks up the file's type and its
    /// localized description, and took more of the main thread than drawing the rows did.
    var filePath: String? {
        switch self {
        case .clip: nil
        case .name(let item): Self.standardPath(item.url)
        case .lookout(let hit): Self.standardPath(URL(filePath: hit.path, directoryHint: .notDirectory))
        }
    }

    var isClip: Bool { clip != nil }

    /// A picture: a picture clip, or a picture or screenshot file. The Pictures scope shows only these.
    var isPicture: Bool {
        switch self {
        case .clip(let clip, _): clip.kind == .picture
        case .name(let item): item.contentType?.conforms(to: .image) == true
        case .lookout(let hit): hit.kind == .image || hit.kind == .screenshot
        }
    }

    /// Meaning took part in finding it ("meaning" tag, "Similar meaning" in the preview).
    var matchedMeaning: Bool {
        switch self {
        case .clip(_, let match): match == .meaning || match == .both
        case .name: false
        case .lookout(let hit): hit.match == .meaning || hit.match == .both
        }
    }

    /// Its words matched ("words" tag, "Same words" in the preview). Name results always match by their words.
    var matchedWords: Bool {
        switch self {
        case .clip(_, let match): match == .words || match == .both
        case .name: true
        case .lookout(let hit): hit.match == .words || hit.match == .both
        }
    }

    /// Pure string work (`HubFilesPath`), no file-system read: rows are compared on every keystroke.
    static func standardPath(_ url: URL) -> String { HubFilesPath.normalized(url).path }
}
