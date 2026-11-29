import Foundation

/// Everything Settings → Features → Flix Pick controls. Persisted as JSON under
/// `flix.settings.v1` (`FlixSettingsRepository`), the key Flix Files used, so existing choices carry
/// over.
///
/// Keys missing from saved data decode to their defaults, so adding a field never loses the rest,
/// and keys this version no longer knows (Flix Files' tile, menu bar item, shortcut, web links, and
/// window suggestions) are ignored when decoding and dropped at the next save. Defaults: on, Flix
/// Pick on, opened files and watched folders tracked. The intelligence switches default on but
/// only do something where their engine is available; none of them sends anything off the Mac.
nonisolated struct FlixSettings: Codable, Equatable, Sendable {
    // MARK: Master switch
    /// Flix Files' old on/off switch, now half of Flix Pick's: Settings shows one **Flix Pick**
    /// switch for ``isEnabled`` and ``showsFlixPick`` together (`FlixSettingsStore.pickIsOn`).
    /// While it is off no source, observer, or background pass runs.
    var isEnabled = true

    // MARK: What it learns from
    var tracksOpenedFiles = true
    /// New, saved, and downloaded files inside ``watchedFolders``.
    var tracksWatchedFolders = true
    /// Folders you open, for the folders Flix Pick suggests beside Save pickers.
    var tracksFolders = true
    var watchedFolders: [FlixWatchedFolder] = FlixPaths.defaultWatchedFolders().map { FlixWatchedFolder(path: $0) }

    // MARK: Intelligence
    /// Apple Intelligence reads cryptic and document files (a caption, the document's kind), for
    /// thread names and the sensitive guard.
    var writesCaptions = true
    var groupsThreads = true
    var guardsSensitiveFiles = true
    var hidesNoise = true
    /// Remembers what you pick in each app's pickers (Flix Pick's "Picked here").
    var learnsDragDestinations = true

    // MARK: Flix Pick
    /// Shows Flix Pick beside other apps' Open and Save pickers. Needs Accessibility permission.
    var showsFlixPick = true
    /// Bundle identifiers of apps where Flix Pick stays hidden ("Not in <App>").
    var flixPickExcludedApps: [String] = []

    init() {}

    /// The watched folders that are switched on.
    var enabledWatchedFolders: [FlixWatchedFolder] { watchedFolders.filter(\.isEnabled) }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case tracksOpenedFiles, tracksWatchedFolders, tracksFolders, watchedFolders
        case writesCaptions, groupsThreads, guardsSensitiveFiles, hidesNoise, learnsDragDestinations
        case showsFlixPick, flixPickExcludedApps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = FlixSettings()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        tracksOpenedFiles = try c.decodeIfPresent(Bool.self, forKey: .tracksOpenedFiles) ?? d.tracksOpenedFiles
        tracksWatchedFolders = try c.decodeIfPresent(Bool.self, forKey: .tracksWatchedFolders) ?? d.tracksWatchedFolders
        tracksFolders = try c.decodeIfPresent(Bool.self, forKey: .tracksFolders) ?? d.tracksFolders
        watchedFolders = try c.decodeIfPresent([FlixWatchedFolder].self, forKey: .watchedFolders) ?? d.watchedFolders
        writesCaptions = try c.decodeIfPresent(Bool.self, forKey: .writesCaptions) ?? d.writesCaptions
        groupsThreads = try c.decodeIfPresent(Bool.self, forKey: .groupsThreads) ?? d.groupsThreads
        guardsSensitiveFiles = try c.decodeIfPresent(Bool.self, forKey: .guardsSensitiveFiles) ?? d.guardsSensitiveFiles
        hidesNoise = try c.decodeIfPresent(Bool.self, forKey: .hidesNoise) ?? d.hidesNoise
        learnsDragDestinations = try c.decodeIfPresent(Bool.self, forKey: .learnsDragDestinations)
            ?? d.learnsDragDestinations
        showsFlixPick = try c.decodeIfPresent(Bool.self, forKey: .showsFlixPick) ?? d.showsFlixPick
        flixPickExcludedApps = try c.decodeIfPresent([String].self, forKey: .flixPickExcludedApps)
            ?? d.flixPickExcludedApps
    }
}

/// A folder Flix watches for new, saved, and downloaded files.
nonisolated struct FlixWatchedFolder: Codable, Identifiable, Hashable, Sendable {
    var path: String
    var isEnabled: Bool
    /// What DOKK last learned about reading it. Only an explicit request (the **Allow…** button)
    /// changes `unknown`, because reading a protected folder makes macOS ask.
    var access: FlixFolderAccessState

    var id: String { path }

    init(path: String, isEnabled: Bool = true, access: FlixFolderAccessState = .unknown) {
        self.path = FlixPaths.standardized(path)
        self.isEnabled = isEnabled
        self.access = access
    }
}

/// Whether DOKK may read a watched folder, as far as it knows.
nonisolated enum FlixFolderAccessState: String, Codable, Sendable {
    /// Never asked. A protected folder stays unwatched until you allow it.
    case unknown
    case allowed
    /// macOS said no, or the folder cannot be read.
    case denied
    /// The folder is not there.
    case missing
}
