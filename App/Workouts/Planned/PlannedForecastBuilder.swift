import GarminAPI
import Insights
import LoopCore

enum PlannedForecastBuilder {
    private typealias B = PlannedBriefingBuilder

    static func forecast(_ plan: PlannedWorkout, similar: [SimilarRun], goals: [GoalSnapshot], time: RunTimeRange?) -> PlannedForecast {
        let kind = B.kind(plan)
        let target = B.paceTarget(plan)
        let reps = kind == .intervals ? B.reps(plan, target: target, maxHeart: nil) : []
        return PlannedForecast(
            time: time, hasRests: plan.steps.flatMap(\.flattened).contains { ($0.kind == .rest || $0.kind == .recovery) && $0.seconds != nil },
            heartRate: B.heartRange(similar).map { Int($0.low.rounded())...Int($0.high.rounded()) }, progression: progression(reps), repeatSize: repeatSize(plan),
            aerobicEffect: B.effectBounds(similar.compactMap(\.aerobicEffect)), load: B.average(similar.compactMap(\.load)).map { Int($0.rounded()) },
            goal: B.timeGoal(kind, goals: goals).flatMap { goal in
                goal.targetPaceSecondsPerKm.map { pace in
                    PlannedGoalGap(kilometers: goal.distanceKm, paceSeconds: pace, gap: target.map { B.goalGap(B.mid($0), goalPace: pace) })
                }
            }
        )
    }

    private static func progression(_ reps: [BriefingRep]) -> PlannedProgression? {
        guard let first = reps.first?.paceSeconds, let last = reps.last?.paceSeconds else { return nil }
        return PlannedProgression(first: first, last: last)
    }

    private static func repeatSize(_ plan: PlannedWorkout) -> PlannedRepeatSize? {
        let group = plan.steps.first { $0.repeats > 1 && !$0.children.isEmpty && !$0.isAccelerations }
        guard let work = group?.children.first(where: { $0.kind == .active || $0.kind == .other }) else { return nil }
        return work.meters.map(PlannedRepeatSize.meters) ?? work.seconds.map(PlannedRepeatSize.seconds)
    }
}
