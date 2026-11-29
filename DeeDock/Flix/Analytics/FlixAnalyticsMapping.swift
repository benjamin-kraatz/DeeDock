import Foundation

// Turns Flix's own models into the closed analytics vocabulary in `AnalyticsFlixEventTypes.swift`.
// Everything here runs on the Mac and keeps only a category, a switch, or a count: names, paths,
// and bundle identifiers stay behind.

extension AnalyticsFlixFolder {
    /// The well-known place a watched folder is, or `other`.
    nonisolated init(path: String, home: String = NSHomeDirectory()) {
        let path = FlixPaths.standardized(path)
        let places: [(String, AnalyticsFlixFolder)] = [
            ("/Desktop", .desktop), ("/Documents", .documents), ("/Downloads", .downloads),
            ("/Library/Mobile Documents/com~apple~CloudDocs", .icloudDrive),
        ]
        self = places.first { FlixPaths.standardized(home + $0.0) == path }?.1 ?? .other
    }
}

extension FlixSettings {
    /// The settings as `setting_changed` (area `flix`) compares them: the reflected model with the
    /// watched folders and Flix Pick's hidden apps as counts (`watched_folder_count`,
    /// `flix_pick_excluded_app_count`). Folder paths and bundle identifiers never appear.
    nonisolated var analyticsProperties: AnalyticsProperties {
        var properties = AnalyticsProperties(reflecting: self)
        properties.renameKey("watched_folders_count", to: "watched_folder_count")
        properties.renameKey("flix_pick_excluded_apps_count", to: "flix_pick_excluded_app_count")
        return properties
    }
}

extension FlixCoordinator {
    /// Flix's person properties: the master switch and the history's size only.
    var analyticsProfile: AnalyticsContextInputs.Flix {
        AnalyticsContextInputs.Flix(enabled: settings.isEnabled, historyCount: history.items.count)
    }
}
