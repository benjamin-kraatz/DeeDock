import Foundation

/// Reads and writes `ClipboardSettings` as JSON under `lookout.clipboard.v1` in the injected defaults. Tests and
/// previews pass a throwaway suite; the test host must never use `.standard`, which is DOKK's own domain.
nonisolated struct ClipboardSettingsRepository: Sendable {
    static let key = "lookout.clipboard.v1"

    // UserDefaults is thread-safe; it isn't marked Sendable.
    nonisolated(unsafe) private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// The saved settings, or the defaults (Clipboard off) when none are saved. Reading never writes or repairs saved
    /// bytes.
    ///
    /// - Throws: Saved data that isn't `Data` or doesn't decode.
    func load() throws -> ClipboardSettings {
        guard let object = defaults.object(forKey: Self.key) else { return ClipboardSettings() }
        guard let data = object as? Data else { throw CocoaError(.coderReadCorrupt) }
        return try JSONDecoder().decode(ClipboardSettings.self, from: data)
    }

    /// The saved settings, or the defaults when they're missing or unreadable (Clipboard stays off then).
    func loadOrDefault() -> ClipboardSettings {
        (try? load()) ?? ClipboardSettings()
    }

    /// Replaces the saved settings.
    ///
    /// - Throws: Encoding errors.
    func save(_ settings: ClipboardSettings) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        defaults.set(try encoder.encode(settings), forKey: Self.key)
    }
}
