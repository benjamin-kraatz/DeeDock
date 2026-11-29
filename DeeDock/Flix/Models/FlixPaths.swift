import Foundation

/// Path helpers shared by the sources, the history, and the access policy.
nonisolated enum FlixPaths {
    /// An absolute path, standardized, without a trailing slash. Every stored path goes through this
    /// so the history's dedupe key is stable.
    static func standardized(_ path: String) -> String {
        let standardized = (path as NSString).standardizingPath
        return standardized.count > 1 && standardized.hasSuffix("/") ? String(standardized.dropLast()) : standardized
    }

    /// `path` for comparisons that must match the way macOS's default volumes do: case-insensitive
    /// and normalization-insensitive (`Documents`, `documents`, and a decomposed spelling are one
    /// folder). Never stored or shown; only compared.
    static func folded(_ path: String) -> String {
        path.precomposedStringWithCanonicalMapping.folding(options: [.caseInsensitive], locale: nil)
            .precomposedStringWithCanonicalMapping
    }

    /// A page's host without `www.`.
    static func displayHost(of url: URL) -> String? {
        guard let host = url.host(percentEncoded: false)?.lowercased(), !host.isEmpty else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// The default watched folders: Desktop, Documents, Downloads, and iCloud Drive.
    static func defaultWatchedFolders(home: String = NSHomeDirectory()) -> [String] {
        ["Desktop", "Documents", "Downloads", "Library/Mobile Documents/com~apple~CloudDocs"].map {
            standardized(home + "/" + $0)
        }
    }

    /// `~/Downloads`, where new files count as downloads even without a source page.
    static func downloads(home: String = NSHomeDirectory()) -> String {
        standardized(home + "/Downloads")
    }
}
