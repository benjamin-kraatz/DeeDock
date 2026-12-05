import Foundation

/// What the person chose for Lookout's Clipboard: keeping what they copy so the Lookout panel finds it by meaning.
/// Persisted as JSON under `lookout.clipboard.v1` (`ClipboardSettingsRepository`).
///
/// Clipboard is opt-in: `isEnabled` stays false until the person turns it on. Keys missing from saved data decode to
/// their defaults, so adding a field never loses the rest.
nonisolated struct ClipboardSettings: Codable, Equatable, Sendable {
    /// How long a clip that isn't pinned is kept after it was last copied.
    enum Retention: String, Codable, CaseIterable, Sendable {
        case sevenDays
        case thirtyDays
        case ninetyDays
        /// Kept until the person removes it, or turns Clipboard off.
        case untilRemoved

        /// The days a clip is kept, or nil when it's kept until removed.
        var days: Int? {
            switch self {
            case .sevenDays: 7
            case .thirtyDays: 30
            case .ninetyDays: 90
            case .untilRemoved: nil
            }
        }

        /// Clips last copied before this moment expire (pinned ones never do); nil when nothing expires.
        func cutoff(now: Date) -> Date? {
            days.map { now.addingTimeInterval(-Double($0) * 86_400) }
        }

        /// The localized choice, as Settings and the panel's preview show it.
        var title: LocalizedStringResource {
            switch self {
            case .sevenDays: .lookoutClipboardRetention7Days
            case .thirtyDays: .lookoutClipboardRetention30Days
            case .ninetyDays: .lookoutClipboardRetention90Days
            case .untilRemoved: .lookoutClipboardRetentionUntilRemoved
            }
        }
    }

    /// An app on the "Don't keep copies from" list. A listed app whose switch is off stays on the list, so the
    /// person can switch it back on (the mockup lists Terminal that way).
    struct ExcludedApp: Codable, Equatable, Hashable, Sendable, Identifiable {
        let bundleID: String
        /// The name macOS gave the app when it was added. Never translated: it's the app's own name.
        var name: String
        /// Copies made while this app is in front are not kept.
        var isExcluded: Bool

        var id: String { bundleID }
    }

    /// The person turned Clipboard on. Turning it off deletes every clip.
    var isEnabled = false
    /// Capture is paused: nothing copied meanwhile is kept, and the clips already kept stay searchable.
    var isPaused = false
    var retention: Retention = .thirtyDays
    var excludedApps: [ExcludedApp] = ClipboardSettings.defaultExcludedApps
    /// The panel's shortcut is on. Off, `panelShortcut` is kept for when it's switched on again.
    var panelShortcutEnabled = true
    /// The combination that opens the Lookout panel while `panelShortcutEnabled` is on.
    var panelShortcut: LookoutPanelShortcutPreset = .default

    init() {}

    /// Keychain Access and Passwords: what they copy is mostly secrets, and not every copy carries the concealed
    /// marker.
    static let defaultExcludedApps = [
        ExcludedApp(bundleID: "com.apple.keychainaccess", name: "Keychain Access", isExcluded: true),
        ExcludedApp(bundleID: "com.apple.Passwords", name: "Passwords", isExcluded: true),
    ]

    /// Capture runs: on and not paused.
    var isCapturing: Bool { isEnabled && !isPaused }

    /// True when copies made while the app `bundleID` is in front must not be kept.
    func excludes(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return excludedApps.contains { $0.isExcluded && $0.bundleID == bundleID }
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, isPaused, retention, excludedApps, panelShortcutEnabled, panelShortcut
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ClipboardSettings()
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        isPaused = try container.decodeIfPresent(Bool.self, forKey: .isPaused) ?? defaults.isPaused
        // A retention a later version added reads as the default rather than failing the whole decode.
        retention = (try? container.decodeIfPresent(Retention.self, forKey: .retention)) ?? defaults.retention
        excludedApps = try container.decodeIfPresent([ExcludedApp].self, forKey: .excludedApps)
            ?? defaults.excludedApps
        panelShortcutEnabled = try container.decodeIfPresent(Bool.self, forKey: .panelShortcutEnabled)
            ?? defaults.panelShortcutEnabled
        // Missing (saved before the choice existed) or a preset a later version added: the default.
        panelShortcut = (try? container.decodeIfPresent(LookoutPanelShortcutPreset.self, forKey: .panelShortcut))
            ?? defaults.panelShortcut
    }
}
