import Foundation

extension NightSilence {
    private typealias C = NotificationPreferencesConstants

    func end(containing date: Date, calendar: Calendar) -> Date? {
        guard start != end else { return nil }
        let clock = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (clock.hour ?? 0) * C.minutesPerHour + (clock.minute ?? 0)
        let crossesMidnight = start > end
        let inside = crossesMidnight ? minute >= start || minute < end : minute >= start && minute < end
        guard inside else { return nil }
        let endsTomorrow = crossesMidnight && minute >= start
        let day = endsTomorrow ? calendar.date(byAdding: .day, value: 1, to: date) ?? date : date
        return calendar.date(bySettingHour: end / C.minutesPerHour, minute: end % C.minutesPerHour, second: 0, of: day)
    }
}
