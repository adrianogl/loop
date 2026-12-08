import Foundation
import Metrics
import TrainingCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func status(
        of workout: TrainerWorkout, history: TrainerHistory, today: Day
    ) -> (status: TrainerDayStatus, run: TrainerRun?) {
        if workout.day > today { return (.planned, nil) }
        guard let run = history.runs.filter({ $0.day == workout.day }).max(by: { $0.meters < $1.meters }) else {
            if workout.day == today { return (.today, nil) }
            let skippable = workout.kind == .optionalEasy || workout.kind == .off
            return (skippable ? .skipped : .missed, nil)
        }
        guard workout.totalMeters > 0 else { return (.done, run) }
        if run.meters < workout.totalMeters * C.doneShare { return (.partial, run) }
        let isQuality = workout.kind == .threshold || workout.kind == .vo2max
        if isQuality, let on = run.activeOnTarget, let total = run.activeTotal, on < total { return (.offTarget, run) }
        return (.done, run)
    }

    public static func pendingTriggers(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> [TrainerTrigger] {
        var triggers: [TrainerTrigger] = []
        let previousStart = today.isoWeekStart.adding(days: -C.daysPerWeek)
        if let week = plan.weeks.first(where: { $0.start == previousStart }),
           !plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) {
            triggers.append(.weekEnded(week.index))
        }
        let oldest = today.isoWeekStart.adding(days: -C.revisitWeeksBack * C.daysPerWeek)
        for week in plan.weeks where week.start >= oldest && week.start <= today
            && plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) {
            let end = week.start.adding(days: C.daysPerWeek)
            let late = history.runs.contains { run in
                run.day >= week.start && run.day < end && run.day <= today && !plan.processedActivityIds.contains(run.activityId)
            }
            if late { triggers.append(.weekRevisited(week.index)) }
        }
        return triggers
    }

    static func findings(
        workouts: [TrainerWorkout], plan: TrainerPlan, history: TrainerHistory, today: Day
    ) -> TrainerFindings {
        var result = TrainerFindings()
        for workout in workouts where workout.day <= today {
            let outcome = status(of: workout, history: history, today: today)
            guard let run = outcome.run, !plan.processedActivityIds.contains(run.activityId) else { continue }
            switch workout.kind {
            case .long:
                let paused = (run.pauses ?? 0) > plannedPauses(of: workout)
                let failed = run.meters < workout.totalMeters * C.longFailShare
                guard failed || paused else { continue }
                result.longPlanned = workout.totalMeters
                result.longDone = run.meters
                result.longDay = workout.day
                result.longFailed = failed
                result.longPaused = paused
                result.longReduced = run.meters < workout.totalMeters * C.longReduceShare
            case .threshold, .vo2max:
                if outcome.status == .offTarget, let on = run.activeOnTarget, let total = run.activeTotal {
                    result.misses.append(TrainerQualityMiss(kind: workout.kind, day: workout.day, onTarget: on, total: total))
                }
            default:
                break
            }
        }
        return result
    }
}
