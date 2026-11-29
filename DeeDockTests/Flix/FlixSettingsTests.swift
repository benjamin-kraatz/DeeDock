import Foundation
import Testing
@testable import DeeDock

/// Flix Pick's settings persist as JSON under `flix.settings.v1` (Flix Files' key), in a throwaway
/// defaults suite here.
struct FlixSettingsTests {
    private let suite = "dokk.tests.flix.\(UUID().uuidString)"

    private func repository() -> (FlixSettingsRepository, UserDefaults) {
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (FlixSettingsRepository(defaults: defaults), defaults)
    }

    @Test func defaultsMatchTheLockedDecisions() throws {
        let (repository, defaults) = repository()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = try repository.load()
        #expect(settings == FlixSettings())
        #expect(settings.isEnabled && settings.showsFlixPick)
        #expect(settings.tracksOpenedFiles && settings.tracksWatchedFolders && settings.tracksFolders)
        #expect(settings.flixPickExcludedApps.isEmpty)
        #expect(settings.watchedFolders.count == 4)
        #expect(settings.watchedFolders.allSatisfy { $0.isEnabled && $0.access == .unknown })
    }

    @Test func settingsRoundTrip() throws {
        let (repository, defaults) = repository()
        defer { defaults.removePersistentDomain(forName: suite) }
        var settings = FlixSettings()
        settings.showsFlixPick = false
        settings.flixPickExcludedApps = ["com.example.writer"]
        settings.watchedFolders = [FlixWatchedFolder(path: "/tmp/watch/", access: .allowed)]
        settings.learnsDragDestinations = false
        try repository.save(settings)
        #expect(FlixSettingsRepository.key == "flix.settings.v1")
        #expect(defaults.data(forKey: FlixSettingsRepository.key) != nil)
        let loaded = try repository.load()
        #expect(loaded == settings)
        #expect(loaded.watchedFolders.first?.path == "/tmp/watch")
    }

    @Test func missingKeysTakeTheirDefaults() throws {
        let (repository, defaults) = repository()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(#"{"showsFlixPick":false}"#.utf8), forKey: FlixSettingsRepository.key)
        let settings = try repository.load()
        #expect(!settings.showsFlixPick)
        #expect(settings.isEnabled && settings.groupsThreads)
        #expect(settings.watchedFolders == FlixSettings().watchedFolders)
    }

    /// Settings Flix Files saved carry keys for its tile, shortcut, and web links, some with values
    /// this version cannot read: they are ignored, and the rest still loads.
    @Test func flixFilesKeysAreIgnored() throws {
        let (repository, defaults) = repository()
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = #"{"isEnabled":false,"showsDockTile":false,"onOpen":"teleport","shortcut":{"keyCode":"x"},"#
            + #""tracksLinks":true,"excludedSites":["bank.example.com"],"groupsThreads":false}"#
        defaults.set(Data(saved.utf8), forKey: FlixSettingsRepository.key)
        let settings = try repository.load()
        #expect(!settings.isEnabled && !settings.groupsThreads)
        #expect(settings.showsFlixPick)
    }

    @Test func unreadableDataFallsBackToDefaults() {
        let (repository, defaults) = repository()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("not data", forKey: FlixSettingsRepository.key)
        #expect(throws: (any Error).self) { try repository.load() }
        #expect(repository.loadOrDefault() == FlixSettings())
    }

    @MainActor @Test func storeUpdatesOneFolderAccess() {
        let store = FlixSettingsStore(repository: nil)
        var changes = 0
        store.changed = { _, _ in changes += 1 }
        let path = store.settings.watchedFolders[2].path
        store.setAccess(.allowed, for: path)
        store.setAccess(.allowed, for: path)
        #expect(store.settings.watchedFolders[2].access == .allowed)
        #expect(changes == 1)
        store.addWatchedFolder("/tmp/projects/", access: .allowed)
        #expect(store.settings.watchedFolders.last?.path == "/tmp/projects")
        store.removeWatchedFolder("/tmp/projects")
        #expect(!store.settings.watchedFolders.contains { $0.path == "/tmp/projects" })
    }
}
