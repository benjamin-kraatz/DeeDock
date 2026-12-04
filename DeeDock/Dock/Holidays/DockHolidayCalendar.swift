import Foundation

/// How the Lichterkette's bulbs light up.
nonisolated enum DockHolidayLightPattern: String, Codable, CaseIterable, Sendable {
    /// Steady, twinkle, chase, and glow in turn, six seconds each.
    case cycle
    /// Every bulb twinkles on its own rhythm.
    case twinkle
}

/// The holiday extras that show on one day. Built by ``DockHolidayCalendar``.
nonisolated struct DockHolidayEffects: Equatable, Sendable {
    /// Advent candles lit on the sprig, 0 when the sprig is not out.
    var candles = 0
    /// The Nikolaus hat on the dock's leading corner.
    var hat = false
    /// The Lichterkette draped along the snow.
    var lights = false
    /// Holo glints on the rim and the pointer's glitter trail.
    var glitter = false
    /// A rocket for every app launch.
    var fireworks = false
    /// The midnight countdown at the end of this day.
    var countdown = false

    static let none = DockHolidayEffects()

    /// Whether anything draws on the dock itself. Fireworks draw in their own panel.
    var drawsOnDock: Bool { candles > 0 || hat || lights || glitter || countdown }
}

/// Maps a local date to its holiday extras, like ``DockWinterSeason`` does for the snow.
///
/// Days change at local midnight in `calendar`'s time zone. The schedule is the one locked in
/// `docs/mockups/dokk-holidays.html`:
/// - Advent candles from the first Advent Sunday to 23 Dec, one more lit each Advent Sunday.
/// - The Nikolaus hat on 6 Dec.
/// - The Lichterkette from 24 Dec to 6 Jan.
/// - Glitter from 30 Dec to 1 Jan.
/// - Launch fireworks on 31 Dec and 1 Jan, and the midnight countdown on 31 Dec.
nonisolated enum DockHolidayCalendar {
    /// The Gregorian calendar in the Mac's time zone. The holidays are Gregorian dates, so the
    /// user's own calendar system (Hebrew, Buddhist, Japanese, …) must not reinterpret them.
    static var localGregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    /// Seconds the countdown runs before midnight.
    static let countdownLength: TimeInterval = 10

    static func effects(on date: Date, calendar: Calendar = DockHolidayCalendar.localGregorian) -> DockHolidayEffects {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return .none }
        var effects = DockHolidayEffects()
        if month == 11 {
            effects.candles = litCandles(on: date, year: year, calendar: calendar)
        } else if month == 12 {
            effects.candles = day <= 23 ? litCandles(on: date, year: year, calendar: calendar) : 0
            effects.hat = day == 6
            effects.lights = day >= 24
            effects.glitter = day >= 30
            effects.fireworks = day == 31
            effects.countdown = day == 31
        } else if month == 1 {
            effects.lights = day <= 6
            effects.glitter = day == 1
            effects.fireworks = day == 1
        }
        return effects
    }

    /// The fourth Advent Sunday of `year`: the last Sunday on or before 24 Dec.
    static func fourthAdvent(year: Int, calendar: Calendar = DockHolidayCalendar.localGregorian) -> Date? {
        guard let christmasEve = calendar.date(from: DateComponents(year: year, month: 12, day: 24)) else { return nil }
        // Gregorian weekday: 1 is Sunday.
        let weekday = calendar.component(.weekday, from: christmasEve)
        return calendar.date(byAdding: .day, value: -(weekday - 1), to: christmasEve)
    }

    /// Candles lit on `date`, a day in November or December of `year`: one per Advent Sunday on or before it.
    private static func litCandles(on date: Date, year: Int, calendar: Calendar) -> Int {
        guard let fourth = fourthAdvent(year: year, calendar: calendar) else { return 0 }
        let today = calendar.startOfDay(for: date)
        return (0..<4).filter { week in
            calendar.date(byAdding: .day, value: -7 * (3 - week), to: fourth).map { $0 <= today } ?? false
        }.count
    }

    /// The countdown's start, 23:59:50 on 31 Dec of `date`'s year, and the midnight it ends at.
    static func countdown(forYearOf date: Date, calendar: Calendar = DockHolidayCalendar.localGregorian) -> (start: Date, midnight: Date)? {
        let year = calendar.component(.year, from: date)
        guard let midnight = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return nil }
        return (midnight.addingTimeInterval(-countdownLength), midnight)
    }

    /// The next moment after `date` when the effects can change: the next local midnight, or the
    /// countdown's start on 31 Dec. Overlays schedule their day checks from this.
    static func nextChange(after date: Date, calendar: Calendar = DockHolidayCalendar.localGregorian) -> Date {
        let midnight = calendar.nextDate(after: date, matching: DateComponents(hour: 0, minute: 0, second: 0),
                                         matchingPolicy: .nextTime) ?? date.addingTimeInterval(3600)
        if let countdown = countdown(forYearOf: date, calendar: calendar), countdown.start > date, countdown.start < midnight {
            return countdown.start
        }
        return midnight
    }
}
