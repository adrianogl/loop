import Foundation
import LoopCore

enum RaceCountdownText {
    private typealias C = RaceCountdownConstants

    static func number(today: Day, race: Day, startingOn start: WeekStart = .current) -> (value: String, unit: String) {
        if let day = nearDay(today: today, race: race, startingOn: start) { return (String(format: C.dayFormat, day), "") }
        return ("\(today.calendarWeeks(until: race, startingOn: start))", C.weeksUnit)
    }

    static func days(today: Day, race: Day) -> String? {
        let days = today.days(until: race)
        return days > 1 ? RacesText.daysText(days) : nil
    }

    static func plan(today: Day, race: Day, startingOn start: WeekStart = .current) -> String {
        if let day = nearDay(today: today, race: race, startingOn: start) { return String(format: C.planDayFormat, day) }
        return String(format: C.planFormat, weeksText(today.calendarWeeks(until: race, startingOn: start)))
    }

    static func list(weeks: Int, days: Int, weather: String?) -> String {
        let detail = weather ?? RacesText.daysText(days)
        return showsWeeks(weeks: weeks, days: days) ? [weeksText(weeks), detail].joined(separator: RacesConstants.captionSeparator) : detail
    }

    static func title(weeks: Int, days: Int) -> String {
        guard showsWeeks(weeks: weeks, days: days) else { return RacesText.countdownText(days: days) }
        return String(format: C.titleFormat, weeksText(weeks), RacesText.daysText(days))
    }

    private static func showsWeeks(weeks: Int, days: Int) -> Bool { weeks > 1 && days > 1 }

    private static func weeksText(_ weeks: Int) -> String { String(format: C.weeksFormat, weeks) }

    private static func nearDay(today: Day, race: Day, startingOn start: WeekStart) -> String? {
        let days = today.days(until: race)
        guard days > 1 else { return RacesText.daysText(days) }
        return today.calendarWeeks(until: race, startingOn: start) == 1 ? TrainerConstants.weekdayFull[race.isoWeekday - 1] : nil
    }
}
