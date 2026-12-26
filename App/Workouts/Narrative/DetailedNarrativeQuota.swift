import Foundation

enum DetailedNarrativeQuota {
    static func nextDay(after now: Date) -> Date { next(.day, after: now) }
    static func nextMonth(after now: Date) -> Date { next(.month, after: now) }

    private static func next(_ component: Calendar.Component, after now: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = DetailedNarrativeConstants.quotaTimeZone
        return calendar.dateInterval(of: component, for: now)?.end ?? now
    }
}
