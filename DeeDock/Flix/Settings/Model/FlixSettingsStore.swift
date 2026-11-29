import Foundation
import Observation

/// The live Flix Pick settings. Saves on every change, reports it as `setting_changed` (area
/// `flix`, see `FlixSettings.analyticsProperties`), and tells the coordinator, which restarts only
/// the parts that changed.
@MainActor @Observable
final class FlixSettingsStore {
    var settings: FlixSettings {
        didSet {
            guard settings != oldValue else { return }
            try? repository?.save(settings)
            // `setting_changed` (area `flix`): counts for lists, never paths or bundle identifiers.
            if repository != nil {
                Analytics.shared.settingsChanged(from: oldValue.analyticsProperties, to: settings.analyticsProperties,
                                                 area: .flix)
            }
            changed?(oldValue, settings)
        }
    }
    /// Called after a change with the old and new values.
    @ObservationIgnored var changed: ((FlixSettings, FlixSettings) -> Void)?
    @ObservationIgnored private let repository: FlixSettingsRepository?

    /// Passing nil keeps settings in memory, for previews.
    init(repository: FlixSettingsRepository?) {
        self.repository = repository
        settings = repository?.loadOrDefault() ?? FlixSettings()
    }

    /// Settings' one **Flix Pick** switch: on only while both the master switch and Flix Pick are.
    ///
    /// Turning it on or off writes both in one change, so someone who had switched Flix Files off
    /// keeps Pick (and the sources it ranks from) off until they turn this on.
    var pickIsOn: Bool {
        get { settings.isEnabled && settings.showsFlixPick }
        set {
            var next = settings
            next.isEnabled = newValue
            next.showsFlixPick = newValue
            settings = next
        }
    }

    /// Updates one watched folder's access without rewriting the list's order.
    func setAccess(_ access: FlixFolderAccessState, for path: String) {
        guard let index = settings.watchedFolders.firstIndex(where: { $0.path == path }),
              settings.watchedFolders[index].access != access else { return }
        settings.watchedFolders[index].access = access
    }

    func addWatchedFolder(_ path: String, access: FlixFolderAccessState) {
        let path = FlixPaths.standardized(path)
        if let index = settings.watchedFolders.firstIndex(where: { $0.path == path }) {
            settings.watchedFolders[index].isEnabled = true
            settings.watchedFolders[index].access = access
        } else {
            settings.watchedFolders.append(FlixWatchedFolder(path: path, access: access))
        }
    }

    func removeWatchedFolder(_ path: String) {
        settings.watchedFolders.removeAll { $0.path == path }
    }
}
