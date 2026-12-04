import Foundation

/// Where DOKK Winter's mode was changed.
nonisolated enum AnalyticsWinterSource: String, AnalyticsToken {
    /// **Snow** in a dock tile's context menu.
    case menu
    /// **Settings → Features → Winter**.
    case settings
}

extension DockWinterMode: AnalyticsToken {}
