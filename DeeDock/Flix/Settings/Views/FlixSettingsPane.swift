import ApplicationServices
import SwiftUI

/// Settings → Flix Pick: the switch and hidden apps, what Pick learns from, the on-device helpers
/// that rank its rows, the history, and privacy.
///
/// Nothing here asks macOS for access by itself: a watched folder's **Allow…** and **Add Folder…**
/// are the only controls that read a protected folder, and only when pressed. Settings never asks
/// for Accessibility either (`FlixPickCard`).
struct FlixSettingsPane: View {
    let flix: FlixCoordinator

    var body: some View {
        FlixSettingsContent(store: flix.settingsStore, requestingAccess: flix.requestingAccess,
                            engines: flix.intelligence.engines, historyCount: flix.history.items.count,
                            requestAccess: { flix.requestAccess($0) },
                            addFolder: { flix.addWatchedFolder($0) },
                            forgetPicks: { flix.intelligence.forgetDragMemory() },
                            clearHistory: { flix.history.clear() })
    }
}

/// The page over plain values and closures, so previews need no live coordinator.
struct FlixSettingsContent: View {
    @Bindable var store: FlixSettingsStore
    let requestingAccess: String?
    let engines: FlixEngineStatus
    let historyCount: Int
    var accessibilityGranted = AXIsProcessTrusted()
    var requestAccess: (String) -> Void = { _ in }
    var addFolder: (URL) -> Void = { _ in }
    var forgetPicks: () -> Void = {}
    var clearHistory: () -> Void = {}

    var body: some View {
        SettingsPageScaffold {
            FlixPickCard(store: store, accessibilityGranted: accessibilityGranted)
            Group {
                FlixTrackingCard(settings: $store.settings)
                FlixWatchedFoldersCard(store: store, requestingAccess: requestingAccess,
                                       requestAccess: requestAccess, addFolder: addFolder)
                FlixIntelligenceCard(settings: $store.settings, engines: engines, forgetPicks: forgetPicks)
                FlixHistoryCard(count: historyCount, clear: clearHistory)
            }
            .disabled(!store.pickIsOn)
            FlixPrivacyNote()
        }
        .navigationTitle(Text(.flixPickName))
    }
}

#if DEBUG
#Preview("Flix Pick settings") {
    FlixSettingsContent(store: FlixSettingsStore(repository: nil), requestingAccess: nil,
                        engines: FlixEngineStatus(lookout: .ready(detail: 4), appleIntelligence: .ready(detail: nil)),
                        historyCount: 128, accessibilityGranted: true)
        .frame(width: 700, height: 900)
}

#Preview("Flix Pick settings, off, German") {
    let store = FlixSettingsStore(repository: nil)
    store.pickIsOn = false
    return FlixSettingsContent(store: store, requestingAccess: nil, engines: FlixEngineStatus(), historyCount: 0,
                               accessibilityGranted: false)
        .environment(\.locale, Locale(identifier: "de"))
        .frame(width: 700, height: 900)
}
#endif
