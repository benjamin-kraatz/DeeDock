import Foundation
import Testing
@testable import DeeDock

@MainActor
struct DockWinterSettingsTests {
    @Test("Documents saved before Winter get Seasonal, and a chosen mode round-trips")
    func persistence() throws {
        var settings = DockSettings.defaults
        settings.winter = DockWinterSettings(mode: .always, snowfall: false)
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(DockSettings.self, from: data).winter == settings.winter)
        var legacy = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "winter")
        let migrated = try JSONDecoder().decode(DockSettings.self, from: JSONSerialization.data(withJSONObject: legacy))
        #expect(migrated.winter == .defaults)
        #expect(migrated.winter.mode == .seasonal)
        #expect(!migrated.winter.everyDisplay)
    }

    @Test("Seasonal follows the hemisphere's winter months")
    func season() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        func day(_ month: Int) throws -> Date { try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: 15))) }
        #expect(DockWinterSeason.isActive(.seasonal, on: try day(12), calendar: calendar, region: "DE"))
        #expect(DockWinterSeason.isActive(.seasonal, on: try day(2), calendar: calendar, region: "DE"))
        #expect(!DockWinterSeason.isActive(.seasonal, on: try day(3), calendar: calendar, region: "DE"))
        #expect(!DockWinterSeason.isActive(.seasonal, on: try day(12), calendar: calendar, region: "AU"))
        #expect(DockWinterSeason.isActive(.seasonal, on: try day(7), calendar: calendar, region: "AU"))
        #expect(!DockWinterSeason.isActive(.off, on: try day(1), calendar: calendar, region: "DE"))
        #expect(DockWinterSeason.isActive(.always, on: try day(7), calendar: calendar, region: "DE"))
    }
}
