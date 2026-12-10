import Foundation
import Testing
@testable import TrainingCore

@Suite struct DayArithmeticTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private static func reference(_ year: Int, _ month: Int, _ day: Int) -> (Int, Int, Int) {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day))!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year!, parts.month!, parts.day!)
    }

    private static func date(_ day: Day) -> Date {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))!
    }

    @Test func normalizesOverflowingComponentsLikeTheCalendar() {
        for (year, month, day) in [(2026, 13, 1), (2026, 0, 1), (2026, 2, 30), (2024, 2, 29), (2023, 2, 29), (2026, 1, 0), (2026, -1, 15), (2026, 12, 32), (2000, 2, 29), (1900, 2, 29)] {
            let built = Day(year: year, month: month, day: day)
            let expected = Self.reference(year, month, day)
            #expect((built.year, built.month, built.day) == expected)
        }
    }

    @Test func addingAndCountingMatchTheCalendarAcrossYears() {
        let start = Day(year: 1999, month: 12, day: 25)
        var current = start
        for offset in 0..<(366 * 4 + 40) {
            let expected = Self.calendar.date(byAdding: .day, value: offset, to: Self.date(start))!
            let parts = Self.calendar.dateComponents([.year, .month, .day], from: expected)
            current = start.adding(days: offset)
            #expect((current.year, current.month, current.day) == (parts.year!, parts.month!, parts.day!))
            #expect(start.days(until: current) == offset)
            #expect(current.days(until: start) == -offset)
            let weekday = (Self.calendar.component(.weekday, from: expected) + 5) % 7 + 1
            #expect(current.isoWeekday == weekday)
        }
    }

    @Test func subtractingDaysCrossesYearsBackwards() {
        let day = Day(year: 2025, month: 1, day: 3)
        #expect(day.adding(days: -3) == Day(year: 2024, month: 12, day: 31))
        #expect(day.adding(days: -369) == Day(year: 2023, month: 12, day: 31))
        #expect(Day(year: 2024, month: 3, day: 1).adding(days: -1) == Day(year: 2024, month: 2, day: 29))
    }
}
