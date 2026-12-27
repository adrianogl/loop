import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerPlan {
    public func isEndedByHand(week start: Day) -> Bool {
        guard let week = weeks.first(where: { $0.start == start }) else { return false }
        return versions.last { $0.trigger == .weekEnded(week.index) }?.closing?.endedByHand == true
    }
}

extension TrainerEngine {
    static func lastEndedDay(ofWeek start: Day) -> Day {
        min(start, start.weekStart).adding(days: C.daysPerWeek - 1)
    }

    static func matchingDay(_ plan: TrainerPlan, week start: Day, today: Day, endsByHand: Bool) -> Day {
        endsByHand || plan.isEndedByHand(week: start) ? max(today, lastEndedDay(ofWeek: start)) : today
    }

    static func givesUpLong(_ plan: TrainerPlan, week start: Day, endsByHand: Bool) -> Bool {
        guard endsByHand || plan.isEndedByHand(week: start) else { return false }
        return !plan.workouts.contains { $0.kind == .long && $0.day.isoWeekStart == start && $0.day > lastEndedDay(ofWeek: start) }
    }

    public static func endableWeek(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerWeek? {
        guard plan.endedOn == nil, today.isoWeekday >= C.firstDayToEndWeek, let week = plan.week(covering: today),
              !plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) else { return nil }
        let racesAhead = plan.workouts.contains { $0.kind == .race && $0.day.isoWeekStart == week.start && $0.day >= today && dayRun(history.runs, on: $0.day) == nil }
        return racesAhead ? nil : week
    }

    public static func openWorkouts(_ plan: TrainerPlan, week: TrainerWeek, history: TrainerHistory, today: Day) -> [TrainerWorkout] {
        plan.workouts.filter { workout in
            workout.day >= today && workout.day <= lastEndedDay(ofWeek: week.start) && workout.day.isoWeekStart == week.start
                && workout.kind != .off && workout.kind != .optionalEasy
                && matchedRun(for: workout, plan: plan, history: history, today: today, endsByHand: true) == nil
        }
        .sorted { $0.day < $1.day }
    }

    public static func endWeek(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date) -> TrainerPlan? {
        guard let week = endableWeek(plan, history: history, today: today) else { return nil }
        return adjust(plan, history: history, today: today, now: now, trigger: .weekEnded(week.index), endsByHand: true)
    }
}
