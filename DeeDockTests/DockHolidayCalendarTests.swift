import Foundation
import Testing
@testable import DeeDock

struct DockHolidayCalendarTests {
    @Test("Each day gets the locked schedule, with Advent counted from the fourth Sunday")
    func schedule() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        func effects(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) throws -> DockHolidayEffects {
            let date = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
            return DockHolidayCalendar.effects(on: date, calendar: calendar)
        }
        // 2026: Advent Sundays are 29 Nov, 6, 13, and 20 Dec. 2027's first is 28 Nov.
        #expect(try effects(2026, 11, 28).candles == 0)
        #expect(try effects(2026, 11, 29).candles == 1)
        #expect(try effects(2026, 12, 6).candles == 2)
        #expect(try effects(2026, 12, 23).candles == 4)
        #expect(try effects(2026, 12, 24).candles == 0)
        #expect(try effects(2027, 11, 28).candles == 1)
        #expect(try effects(2026, 12, 6).hat && !effects(2026, 12, 7).hat)
        #expect(try !effects(2026, 12, 23).lights && effects(2026, 12, 24).lights && effects(2027, 1, 6).lights)
        #expect(try !effects(2027, 1, 7).lights)
        #expect(try !effects(2026, 12, 29).glitter && effects(2026, 12, 30).glitter && effects(2027, 1, 1).glitter)
        #expect(try !effects(2026, 12, 30).fireworks && effects(2026, 12, 31).fireworks && effects(2027, 1, 1).fireworks)
        #expect(try effects(2026, 12, 31).countdown && !effects(2027, 1, 1).countdown)
        // Days turn over at local midnight.
        #expect(try !effects(2026, 12, 5, hour: 23).hat && effects(2026, 12, 6, hour: 0).hat)

        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18)))
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 59, second: 50)))
        #expect(DockHolidayCalendar.nextChange(after: evening, calendar: calendar) == start)
        #expect(DockHolidayCalendar.countdown(forYearOf: evening, calendar: calendar)?.midnight
            == calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    }
}
