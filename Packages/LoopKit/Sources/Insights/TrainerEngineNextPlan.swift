import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func isNextPlanDue(_ plan: TrainerPlan, today: Day) -> Bool {
        guard let start = plan.next?.start.isoWeekStart else { return false }
        if today.isoWeekStart >= start { return true }
        guard today.isoWeekStart.adding(days: C.daysPerWeek) >= start,
              let current = plan.weeks.first(where: { $0.start == today.isoWeekStart }) else { return false }
        return plan.versions.contains { $0.trigger == .weekEnded(current.index) }
    }

    public static func startingNextPlan(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date) -> TrainerPlan {
        guard let next = plan.next else { return plan }
        let start = max(next.start, today)
        let earlier = (0..<start.isoWeekStart.days(until: start)).reduce(0.0) { total, offset in
            let day = start.isoWeekStart.adding(days: offset)
            let done = history.runs.filter { $0.day == day }.reduce(0.0) { $0 + $1.meters }
            guard done == 0, day >= today, day <= plan.endedOn ?? day else { return total + done }
            return total + (plan.workouts.first { $0.day == day }?.totalMeters ?? 0)
        }
        let fresh = create(
            target: next.target, structure: next.structure, strength: plan.strength, history: history, today: today, now: now,
            startMeters: next.startMeters, peakMeters: next.peakMeters, lightWeeks: next.lightWeeks, longMode: next.longMode,
            dayPreference: next.dayPreference, paceOverrides: next.paceOverrides, outAndBack: plan.outAndBack, start: start,
            hills: next.hills, longFinish: plan.cycle == nil ? .progressive : plan.longPlan.finish, earlierMeters: earlier
        )
        guard let firstWeek = fresh.weeks.map(\.start).min() else { return plan }
        let ending = min(start.adding(days: -1), plan.endedOn ?? start)
        var old = plan
        old.weeks = plan.weeks.filter { $0.start < firstWeek && $0.start <= ending }
        let lowest = min(fresh.weeks.map(\.index).min() ?? 1, 1)
        let highest = old.weeks.map(\.index).max() ?? 0
        let moved = shiftingWeeks(old, by: min(lowest - 1 - highest, 0))
        var result = fresh
        result.weeks = moved.weeks + fresh.weeks
        result.workouts = plan.workouts.filter { $0.day <= ending } + fresh.workouts.filter { $0.day >= start }.map { workout in
            guard history.runs.contains(where: { $0.day == workout.day }) else { return workout }
            return plan.workouts.first { $0.day == workout.day && $0.day <= plan.endedOn ?? $0.day } ?? workout
        }
        let number = plan.versions.last?.number ?? 0
        let indexes = Set(moved.weeks.map(\.index))
        result.versions = moved.versions.filter { version in
            switch version.trigger {
            case .weekEnded(let index), .weekRevisited(let index): indexes.contains(index)
            default: true
            }
        } + fresh.versions.map { version in
            var renumbered = version
            renumbered.number += number
            return renumbered
        }
        result.processedActivityIds = plan.processedActivityIds
        result.weekOriginals = plan.weekOriginals.filter { $0.key < firstWeek }
        result.weeks = withPlannedMeters(
            result.weeks, workouts: result.workouts, structure: result.structure, target: result.target, history: history, today: start,
            paces: result.paces
        )
        return result
    }
}
