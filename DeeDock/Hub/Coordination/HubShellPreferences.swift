import Foundation

/// What the Hub remembers between openings: the last tab, and where its window goes for each dock.
///
/// Stored as one JSON value under ``defaultsKey``, separate from `DockSettings`, because the Hub is
/// app-wide while dock settings are per display. A missing or unreadable value yields the defaults;
/// unknown keys, such as the retired `detached` and `detachedFrame`, are ignored.
struct HubShellPreferences: Codable, Equatable {
    static let defaultsKey = "hub.shell.v1"

    /// The tab the Hub showed when it last closed. It opens on this tab again.
    var lastTab: HubTab = .apps
    /// Window placements by the stable identity of the display whose dock opens the Hub. A display
    /// without one uses the default place above its dock.
    private(set) var placements: [String: HubWindowPlacement] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        lastTab = (try? values.decodeIfPresent(HubTab.self, forKey: .lastTab)) ?? .apps
        placements = (try? values.decodeIfPresent([String: HubWindowPlacement].self, forKey: .placements)) ?? [:]
    }

    /// Remembers that the person moved or resized the window to `frame` on `display`.
    ///
    /// Both the dock that opened the Hub and the dock on `display` get the placement: after the
    /// window is dragged to another display, either tile brings it back to the same spot.
    mutating func remember(_ frame: CGRect, on display: HubDisplay, openedFrom displayID: String) {
        let placement = HubWindowPlacement(frame: frame, on: display)
        placements[displayID] = placement
        placements[display.id] = placement
    }

    /// Forgets the placement for `displayID`'s dock, so the Hub opens above that dock again.
    mutating func forgetPlacement(for displayID: String) {
        placements[displayID] = nil
    }

    /// Reads the stored preferences, or the defaults when none are stored or they cannot be read.
    static func load(from defaults: UserDefaults) -> HubShellPreferences {
        guard let data = defaults.data(forKey: defaultsKey),
              let value = try? JSONDecoder().decode(HubShellPreferences.self, from: data) else { return .init() }
        return value
    }

    /// Writes the preferences. Placements for a display macOS gives no stable identity last until
    /// DOKK quits (see `DisplayIdentityResolver`), so they are left out. Encoding a plain value
    /// cannot fail in practice; a failure keeps the previous value.
    func save(to defaults: UserDefaults) {
        var stored = self
        stored.placements = placements.filter { !$0.key.hasPrefix("session.") }
        guard let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
