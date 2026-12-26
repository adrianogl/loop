import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func reviewedLong(_ plan: TrainerPlan, history: TrainerHistory) -> TrainerLongPlan? {
        guard plan.longMode == .blocks else { return nil }
        let start = plan.versions.lastIndex { changesLongMode($0.trigger) }.map { $0 + 1 } ?? 0
        let closings = plan.versions[start...].compactMap { version -> (week: TrainerWeek, state: TrainerClosingState)? in
            guard case .weekEnded(let index) = version.trigger, let state = version.closing,
                  let week = plan.weeks.first(where: { $0.index == index }) else { return nil }
            return (week, state)
        }
        guard let base = closings.indices.first(where: { start in
            closedLongs(plan, weeks: closings[start...].map(\.week)).allSatisfy { isAnalyzed($0, plan: plan, history: history) }
        }) else { return nil }
        let state = closings[base].state
        var replay = plan
        replay.processedActivityIds = []
        replay.apply(TrainerLongPlan(mode: .blocks, stage: state.currentLongStage, streak: state.currentLongStageStreak, misses: state.longStageMisses, finish: plan.longPlan.finish, finishMisses: plan.longFinishMisses))
        let reviewed = closeLongBlocks(plan: replay, workouts: closedLongs(plan, weeks: closings[base...].map(\.week)), history: history).long
        let saved = plan.longPlan
        guard (reviewed.stage, reviewed.streak, reviewed.misses) != (saved.stage, saved.streak, saved.misses) else { return nil }
        return reviewed
    }

    private static func changesLongMode(_ trigger: TrainerTrigger) -> Bool {
        switch trigger {
        case .longModeChanged: return true
        case .edited(let edit): return edit.longMode != nil
        default: return false
        }
    }

    private static func closedLongs(_ plan: TrainerPlan, weeks: [TrainerWeek]) -> [TrainerWorkout] {
        let starts = Set(weeks.map(\.start))
        return plan.workouts.filter { $0.kind == .long && starts.contains($0.day.isoWeekStart) }
    }

    private static func isAnalyzed(_ workout: TrainerWorkout, plan: TrainerPlan, history: TrainerHistory) -> Bool {
        let weekEnd = workout.day.isoWeekStart.adding(days: C.daysPerWeek - 1)
        guard let run = matchedRun(for: workout, plan: plan, history: history, today: weekEnd) else { return true }
        return run.pauses != nil
    }
}
