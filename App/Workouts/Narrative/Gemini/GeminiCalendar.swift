import Foundation
import LoopCore

enum GeminiCalendar {
    static let timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt

    static func day(_ now: Date) -> Day {
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return Day(year: parts.year ?? 0, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    static func nextDay(after now: Date) -> Date { next(.day, after: now) }
    static func nextMonth(after now: Date) -> Date { next(.month, after: now) }

    static func nextMonthName(after now: Date = .now) -> String { TodayConstants.months[day(nextMonth(after: now)).month - 1] }

    static func reservedForNewRuns(_ now: Date) -> Int {
        let length = calendar.range(of: .day, in: .month, for: now)?.count ?? 0
        let left = length - calendar.component(.day, from: now) + 1
        let runs = left * GeminiConstants.reservedRunsPerWeek
        return (runs + GeminiConstants.daysPerWeek - 1) / GeminiConstants.daysPerWeek
    }

    private static func next(_ component: Calendar.Component, after now: Date) -> Date {
        calendar.dateInterval(of: component, for: now)?.end ?? now
    }

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
