import Foundation

/// When the dock wears its winter coat: a snow cap on the glass, corner frost, and falling snow.
nonisolated enum DockWinterMode: String, Codable, CaseIterable, Sendable {
    case off
    /// December to February, or June to August where the Mac's region is in the southern hemisphere.
    case seasonal
    case always
}

/// App-wide winter preferences, nested in ``DockSettings``. Seasonal by default, so the snow
/// arrives on its own each winter, including for documents saved before Winter existed.
nonisolated struct DockWinterSettings: Codable, Equatable, Sendable {
    var mode: DockWinterMode = .seasonal
    /// Whether flakes fall above the dock. The cap and frost stay when this is off, and so do the
    /// knock-off and melt, which only run while the pointer is on the dock.
    var snowfall = true
    /// Whether every display's dock shows winter. Off by default to save battery: only the dock on
    /// the main display (the one with the menu bar) does, which on one display is every dock.
    var everyDisplay = false
    /// Whether DOKK Holidays add their date-bound extras on top of the winter coat: Advent candles,
    /// the Nikolaus hat, the Lichterkette, glitter, and New Year fireworks. They follow ``mode`` and
    /// the main-display rule, but not the season, so they also show on a summer Christmas.
    var holidays = true
    /// How the Lichterkette's bulbs light up. The controller on the cable switches it too.
    var lightPattern = DockHolidayLightPattern.cycle

    static let defaults = DockWinterSettings()

    private enum CodingKeys: String, CodingKey { case mode, snowfall, everyDisplay, holidays, lightPattern }

    init(mode: DockWinterMode = .seasonal, snowfall: Bool = true, everyDisplay: Bool = false,
         holidays: Bool = true, lightPattern: DockHolidayLightPattern = .cycle) {
        self.mode = mode
        self.snowfall = snowfall
        self.everyDisplay = everyDisplay
        self.holidays = holidays
        self.lightPattern = lightPattern
    }

    /// Whether a dock on a display shows winter when its mode is active.
    func shows(onPrimaryDisplay isPrimary: Bool) -> Bool {
        isPrimary || everyDisplay
    }

    /// Keys added later decode to their defaults so an older document still loads.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        mode = try values.decodeIfPresent(DockWinterMode.self, forKey: .mode) ?? .seasonal
        snowfall = try values.decodeIfPresent(Bool.self, forKey: .snowfall) ?? true
        everyDisplay = try values.decodeIfPresent(Bool.self, forKey: .everyDisplay) ?? false
        holidays = try values.decodeIfPresent(Bool.self, forKey: .holidays) ?? true
        lightPattern = (try? values.decodeIfPresent(DockHolidayLightPattern.self, forKey: .lightPattern)) ?? .cycle
    }

    /// Whether DOKK Holidays may show on a dock with these settings. The calendar decides which.
    var showsHolidays: Bool { mode != .off && holidays }
}

/// Decides whether a winter mode is showing on a given day.
nonisolated enum DockWinterSeason {
    /// Regions that lie mostly south of the equator, so their winter falls in June to August.
    /// Only the season's months come from this; nothing about the region leaves the Mac.
    static let southernRegions: Set<String> = [
        "AO", "AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MU", "MW", "MZ", "NA", "NC",
        "NZ", "PE", "PF", "PG", "PY", "RE", "SZ", "UY", "ZA", "ZM", "ZW",
    ]

    /// Whether `mode` shows snow on `date`. `region` is an ISO 3166 code such as `Locale.current.region`.
    static func isActive(_ mode: DockWinterMode, on date: Date, calendar: Calendar = .current,
                         region: String? = Locale.current.region?.identifier) -> Bool {
        switch mode {
        case .off: return false
        case .always: return true
        case .seasonal:
            let month = calendar.component(.month, from: date)
            let southern = region.map(southernRegions.contains) ?? false
            return southern ? (6...8).contains(month) : (month == 12 || month <= 2)
        }
    }
}
