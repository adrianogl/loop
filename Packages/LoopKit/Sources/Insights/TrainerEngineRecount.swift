import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func isProcessed(_ run: TrainerRun, in plan: TrainerPlan) -> Bool {
        run.activityIds.allSatisfy(plan.processedActivityIds.contains)
    }

    static func isPartlyProcessed(_ run: TrainerRun, in plan: TrainerPlan) -> Bool {
        run.activityIds.contains(where: plan.processedActivityIds.contains)
    }

    static func reopeningLong(_ plan: TrainerPlan, week index: Int, history: TrainerHistory) -> (plan: TrainerPlan, day: Day)? {
        guard let week = plan.weeks.first(where: { $0.index == index }),
              let closure = plan.versions.lastIndex(where: { $0.trigger == .weekEnded(index) }), let state = plan.versions[closure].closing,
              plan.versions[(closure + 1)...].allSatisfy({ keepsLongState($0.trigger, week: index) }) else { return nil }
        let end = week.start.adding(days: C.daysPerWeek - 1)
        for workout in plan.workouts where workout.kind == .long && workout.day.isoWeekStart == week.start {
            guard let run = matchedRun(for: workout, plan: plan, history: history, today: end), !isProcessed(run, in: plan) else { continue }
            let ids = Set(run.activityIds + history.runs.filter { $0.day == workout.day }.map(\.activityId))
            guard ids.contains(where: plan.processedActivityIds.contains) else { continue }
            var reopened = plan
            state.applyLong(to: &reopened)
            reopened.processedActivityIds.removeAll(where: ids.contains)
            return (reopened, workout.day)
        }
        return nil
    }

    private static func keepsLongState(_ trigger: TrainerTrigger, week index: Int) -> Bool {
        switch trigger {
        case .weekRevisited(let revisited): revisited == index
        case .weekEnded, .longModeChanged, .created: false
        case .edited(let edit): edit.target == nil && edit.startMeters == nil && edit.peakMeters == nil && edit.longMode == nil
        case .request(let request): isRulesRefresh(trigger) || request.category != .goalChanged && request.category != .other
        case .strengthChanged, .lightWeek, .readiness, .workout: true
        }
    }
}
