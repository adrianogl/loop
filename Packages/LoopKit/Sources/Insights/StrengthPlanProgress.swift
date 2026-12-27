import Foundation
import LoopCore

extension StrengthPlan {
    public var lengthInDays: Int {
        start.days(until: end) + 1
    }

    public var totalWeeks: Int {
        max(1, (lengthInDays + StrengthPlanConstants.daysPerWeek - 1) / StrengthPlanConstants.daysPerWeek)
    }

    public var weekdays: Set<Int> {
        Set(sessions.map(\.weekday))
    }

    public func week(on day: Day) -> Int {
        min(max(start.days(until: day) / StrengthPlanConstants.daysPerWeek + 1, 1), totalWeeks)
    }

    public func doneCount(done: [Day: Int], mfit: [TrainerStrengthSession] = [], pauses: MFITPauses = .none, raceDay: Day? = nil) -> Int {
        Set(done.keys.filter { isActive(on: $0) }.map(\.isoWeekStart)).reduce(0) { total, week in
            let teacher = mfit.filter { !pauses.covers(week.firstDay(onISOWeekday: $0.weekday)) }
            let tally = StrengthTally.week(
                start: week, sessions: teacher + sessions(weekStarting: week, raceDay: raceDay), done: done, isPlanActive: isActive
            )
            return total + (tally.first { $0.source == .trainer }?.done ?? 0)
        }
    }

    public static func firstSessionDay(weekdays: Set<Int>, from day: Day) -> Day? {
        guard !weekdays.isEmpty else { return nil }
        return (0..<StrengthPlanConstants.daysPerWeek).map { day.adding(days: $0) }.first { weekdays.contains(weekday(of: $0)) }
    }

    public func repeated(after today: Day, now: Date = .now) -> StrengthPlan {
        let first = today.adding(days: 1)
        let newStart = Self.firstSessionDay(weekdays: weekdays, from: first) ?? first
        let newValidity: StrengthPlanValidity = switch validity {
        case .weeks(let count): .weeks(count)
        case .untilDate, .untilRace: .untilDate(newStart.adding(days: lengthInDays - 1))
        }
        return StrengthPlan(objective: objective, sessions: sessions, start: newStart, validity: newValidity, builder: builder, createdAt: now)
    }

    static func weekday(of day: Day) -> Int {
        day.isoWeekday
    }
}
