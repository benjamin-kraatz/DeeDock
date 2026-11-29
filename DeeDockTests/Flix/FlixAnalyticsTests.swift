import Foundation
import Testing
@testable import DeeDock

/// Flix's analytics: the on-device reductions (app categories, folders) and that paths and bundle
/// identifiers never reach a settings property.
@MainActor
struct FlixAnalyticsTests {
    // MARK: Events

    @Test func folderAccessUsesItsSpecName() {
        #expect(AnalyticsEvent.flixFolderAccess(.denied, folder: .downloads).record.name == "flix_folder_access")
    }

    // MARK: On-device reductions

    @Test func appCategoriesComeFromWhatAnAppDeclares() {
        #expect(FlixAppCategory.allCases.map(\.rawValue)
                == ["browser", "mail", "chat", "office", "design", "developer", "finder", "other", "none"])
        #expect(FlixAppCategory.from(appStoreCategory: "public.app-category.social-networking") == .chat)
        #expect(FlixAppCategory.from(appStoreCategory: "public.app-category.business") == .office)
        #expect(FlixAppCategory.from(appStoreCategory: "public.app-category.photography") == .design)
        #expect(FlixAppCategory.from(appStoreCategory: "public.app-category.developer-tools") == .developer)
        #expect(FlixAppCategory.from(appStoreCategory: "public.app-category.games") == .other)
        #expect(FlixAppCategory.of(bundleIdentifier: "com.apple.finder", bundleURL: nil) == .finder)
        #expect(FlixAppCategory.of(bundleIdentifier: nil, bundleURL: nil) == FlixAppCategory.none)
    }

    @Test func foldersHideTheirPath() {
        #expect(AnalyticsFlixFolder(path: "/Users/x/Downloads", home: "/Users/x") == .downloads)
        #expect(AnalyticsFlixFolder(path: "/Users/x/Library/Mobile Documents/com~apple~CloudDocs", home: "/Users/x")
                == .icloudDrive)
        #expect(AnalyticsFlixFolder(path: "/Users/x/Clients/Oak", home: "/Users/x") == .other)
    }

    @Test func settingsReportCountsNeverPathsOrApps() {
        var before = FlixSettings()
        before.watchedFolders = [FlixWatchedFolder(path: "/Users/x/Downloads")]
        var after = before
        after.watchedFolders.append(FlixWatchedFolder(path: "/Users/x/Clients/Oak & Ash"))
        after.flixPickExcludedApps = ["com.example.writer"]
        let properties = after.analyticsProperties
        #expect(properties["watched_folder_count"] == AnalyticsValue(2))
        #expect(properties["flix_pick_excluded_app_count"] == AnalyticsValue(1))
        let changed = AnalyticsSettingChange.changes(from: before.analyticsProperties, to: properties)
            .compactMap { $0.properties["key"]?.displayText }
        #expect(Set(changed) == ["watched_folder_count", "flix_pick_excluded_app_count"])
        let text = properties.payload.values.compactMap { $0 as? String }
        #expect(!text.contains { $0.contains("Oak") || $0.contains("example") || $0.contains("/Users") })
    }
}
