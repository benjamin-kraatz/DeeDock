import SwiftUI

/// App-wide preferences. These stay usable even when display configuration cannot be loaded.
/// Only Tile Menus is stored in the dock settings document, so only its switch freezes while that
/// document is unreadable.
struct GeneralPageContent: View {
    let page: SettingsPage
    let context: SettingsContext
    @Environment(\.appUpdater) private var updater

    var body: some View {
        switch page {
        case .about, .softwareUpdate:
            about
        case .menuBar:
            MenuBarIconSettingsCard(controller: context.menuBarIcon)
        case .startup:
            let controller = context.loginItems
            LoginItemSettingsCard(status: controller.status, pendingOperation: controller.pendingOperation,
                                  errorMessage: controller.errorMessage,
                                  setEnabled: { controller.setEnabled($0) },
                                  cancelRequest: { controller.cancelRequest() },
                                  refresh: controller.refresh, openSettings: controller.openSystemSettings,
                                  dismissError: controller.dismissError)
                .onAppear { controller.refresh() }
        case .tileMenus:
            TileMenuSettingsCard(isOn: context.source().binding(\.groupTileMenus), locked: context.isLocked())
        case .privacy:
            AnalyticsSettingsCard(analytics: .shared)
        default:
            EmptyView()
        }
    }

    /// Version and updates share one page. Previews have no updater, so there the page is just
    /// the version and acknowledgements.
    @ViewBuilder private var about: some View {
        if let updater {
            UpdateSettingsCard(currentVersion: AppVersionInfo.current.settingsValue,
                               automaticallyChecks: updater.automaticallyChecksForUpdates,
                               automaticallyInstalls: updater.automaticallyInstallsUpdates,
                               allowsAutomaticInstalls: updater.allowsAutomaticUpdates,
                               canCheck: updater.canCheckForUpdates, updateAvailable: updater.updateAvailable,
                               startupFailed: updater.startupFailed, updateInProgress: updater.updateInProgress,
                               installWhenIdle: updater.awareness.installWhenIdle,
                               setAutomaticallyChecks: updater.setAutomaticallyChecksForUpdates,
                               setAutomaticallyInstalls: updater.setAutomaticallyInstallsUpdates,
                               setInstallWhenIdle: updater.setInstallWhenIdle,
                               check: { updater.checkForUpdates(source: .settings) })
        } else {
            AppAboutCard(version: AppVersionInfo.current.settingsValue)
        }
        AppAcknowledgementsCard()
    }
}
