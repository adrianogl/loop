import LoopCore

enum MFITReturnOptions {
    static func dates(today: Day) -> [Day] {
        var first = Day(year: today.year, month: today.month + 1, day: 1)
        if today.days(until: first) < MFITAccountConstants.minimumReturnDays {
            first = Day(year: today.year, month: today.month + 2, day: 1)
        }
        let monday = first.isoWeekStart == first ? first : first.isoWeekStart.adding(days: 7)
        return first == monday ? [first] : [first, monday]
    }

    static func choices(today: Day, selected: Day?) -> [Day] {
        Set(dates(today: today) + [selected].compactMap { $0 }).sorted()
    }
}
