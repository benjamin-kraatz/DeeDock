import Foundation
import UniformTypeIdentifiers

/// One entry of DOKK's recent-files history: a file or folder and what last happened to it.
///
/// A value snapshot kept in DOKK's own history (`FlixHistory`), which Flix Pick ranks from. Sources
/// only feed it; nothing here ever touches the file. The identity (`id`) survives later events for
/// the same path, so per-item annotations (the sensitive guard's verdict) stay attached.
///
/// Histories written by Flix Files (removed) may also hold app and web page rows and file
/// identities; apps and links still decode and are skipped by Flix Pick, and the identity key is
/// ignored when decoding.
nonisolated struct FlixItem: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    /// Standardized absolute path for files, folders, and apps. Nil for links.
    var path: String?
    /// The page for a link item. Nil for files.
    var link: FlixLink?
    /// Display name as Finder shows it, or the page title.
    var name: String
    var kind: FlixItemKind
    /// The latest thing that happened.
    var activity: FlixActivity
    /// When `activity` happened. The list is sorted by this, newest first.
    var date: Date
    /// When the history first recorded the item.
    var firstSeen: Date
    /// The page a download came from, as Flix Files' web links stored it after verifying it. Only
    /// rows saved by Flix Files carry one; nothing records or reads it any more.
    var sourcePage: URL?
    /// True when Flix Files stored ``sourcePage`` after verifying it. Kept for saved rows only.
    var sourcePageIsVerified: Bool?
    /// The download page's host, as Flix Files stored it. Kept for saved rows only: no source
    /// reports it any more.
    var sourceHost: String?
    /// The uniform type identifier, when known.
    var contentTypeIdentifier: String?
    var byteSize: Int64?
    /// Flagged in Flix Files. Flagged items never age out of the history; nothing flags new ones.
    var isFlagged: Bool
    /// Set for apps, so icons do not depend on the path.
    var bundleIdentifier: String?

    /// - Parameter sourceHost: Defaults to `sourcePage`'s host.
    init(id: UUID = UUID(), path: String? = nil, link: FlixLink? = nil, name: String, kind: FlixItemKind,
         activity: FlixActivity, date: Date, firstSeen: Date? = nil, sourcePage: URL? = nil, sourceHost: String? = nil,
         contentTypeIdentifier: String? = nil, byteSize: Int64? = nil, isFlagged: Bool = false,
         bundleIdentifier: String? = nil) {
        self.id = id
        self.path = path
        self.link = link
        self.name = name
        self.kind = kind
        self.activity = activity
        self.date = date
        self.firstSeen = firstSeen ?? date
        self.sourcePage = sourcePage
        self.sourceHost = sourceHost ?? sourcePage.flatMap(FlixPaths.displayHost)
        self.contentTypeIdentifier = contentTypeIdentifier
        self.byteSize = byteSize
        self.isFlagged = isFlagged
        self.bundleIdentifier = bundleIdentifier
    }

    /// The file URL for a file, folder, or app item.
    var url: URL? { path.map { URL(fileURLWithPath: $0) } }

    /// The history's dedupe key: one item per path, and one per page.
    var key: String { Self.key(path: path, link: link?.url) }

    static func key(path: String?, link: URL?) -> String {
        if let path { return "file:" + path }
        return "link:" + (link?.absoluteString ?? "")
    }

    var contentType: UTType? { contentTypeIdentifier.flatMap(UTType.init) }

    /// The containing folder's name ("Downloads"), for the analysis prompt. From the path alone
    /// (``FlixFolderNames``), so it never reads the disk.
    var folderName: String? {
        guard let path else { return nil }
        let parent = (path as NSString).deletingLastPathComponent
        return parent.isEmpty ? nil : FlixFolderNames.displayName(of: parent)
    }

    /// Whether the item lies inside `folder` (a standardized absolute path), at any depth.
    func isInside(_ folder: String) -> Bool {
        guard let path else { return false }
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        return path.hasPrefix(prefix)
    }
}

/// One thing a source observed, before the history merges it into an item.
nonisolated struct FlixActivityEvent: Sendable, Equatable {
    var path: String?
    var link: FlixLink?
    var name: String
    var kind: FlixItemKind
    var activity: FlixActivity
    var date: Date
    var contentTypeIdentifier: String?
    var byteSize: Int64?
    var bundleIdentifier: String?

    init(path: String? = nil, link: FlixLink? = nil, name: String, kind: FlixItemKind, activity: FlixActivity,
         date: Date, contentTypeIdentifier: String? = nil, byteSize: Int64? = nil, bundleIdentifier: String? = nil) {
        self.path = path.map(FlixPaths.standardized)
        self.link = link
        self.name = name
        self.kind = kind
        self.activity = activity
        self.date = date
        self.contentTypeIdentifier = contentTypeIdentifier
        self.byteSize = byteSize
        self.bundleIdentifier = bundleIdentifier
    }

    var key: String { FlixItem.key(path: path, link: link?.url) }
}
