import Insights
import LoopCore

enum TodayWeekBars {
    private typealias C = TodayWeekBarsConstants

    static func make(_ days: [WeeklyDay], strength: [Day: DSWeekStrength] = [:], today: Day) -> [DSWeekBar] {
        days.map { day in
            let state = state(day, today: today)
            return DSWeekBar(
                day: day.day, letter: day.weekday.prefix(1).uppercased(), planned: day.plannedKm, done: day.doneKm, state: state,
                isToday: day.day == today, accessibility: accessibility(day, state: state, strength: strength[day.day]), strength: strength[day.day]
            )
        }
    }

    static func challenge(_ challenge: PhaseChallenge) -> String {
        String(format: TodayConstants.weekChallengeFormat, GamificationText.challengeDoneCount(challenge), challenge.ticks.count)
    }

    private static func state(_ day: WeeklyDay, today: Day) -> DSWeekBarState {
        if day.doneKm != nil { return .done }
        guard day.plannedKm != nil else { return .off }
        if day.day == today { return .today }
        return day.day < today ? .missed : .planned
    }

    private static func accessibility(_ day: WeeklyDay, state: DSWeekBarState, strength: DSWeekStrength?) -> String {
        let weekday = WeeklyReportBuilder.weekdayName(day.day)
        let planned = day.plannedKm.map { String(format: C.plannedFormat, TodayText.decimal($0, fractionDigits: 1)) }
        let done = day.doneKm.map { String(format: C.doneFormat, TodayText.decimal($0, fractionDigits: 1)) }
        let status: String? = switch state {
        case .missed: C.missed
        case .off: C.off
        case .today: C.today
        case .done, .planned: nil
        }
        return [weekday, done, planned, status, strength.map(strengthLabel)].compactMap { $0 }.joined(separator: C.separator)
    }

    private static func strengthLabel(_ strength: DSWeekStrength) -> String {
        let title = String(format: C.strengthFormat, strength.title)
        guard let minutes = strength.minutes else { return title }
        return title + C.separator + String(format: strength.isDone ? C.strengthDoneFormat : C.strengthPlannedFormat, minutes)
    }
}
