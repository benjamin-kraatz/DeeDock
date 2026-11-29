import SwiftUI

/// What Flix Pick learns from: files you open, files that arrive in the watched folders, and
/// folders you open (for Save pickers).
struct FlixTrackingCard: View {
    @Binding var settings: FlixSettings

    var body: some View {
        SettingsCard(title: .flixSettingsLearnsFrom) {
            SettingsToggleRow(title: .flixSettingsTrackOpened, subtitle: .flixSettingsTrackOpenedHelp,
                              isOn: $settings.tracksOpenedFiles)
            SettingsToggleRow(title: .flixSettingsTrackWatched, subtitle: .flixSettingsTrackWatchedHelp,
                              isOn: $settings.tracksWatchedFolders)
            SettingsToggleRow(title: .flixSettingsTrackFolders, subtitle: .flixSettingsTrackFoldersHelp,
                              isOn: $settings.tracksFolders)
        }
    }
}
