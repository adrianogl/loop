import GarminAPI
import Insights
import LoopCore

extension TrainerModel {
    func gelPlan(_ workout: TrainerWorkout, run: TrainerRun?) -> GelPlan? {
        guard let estimate = timeEstimate(workout, run: run) else { return nil }
        let seconds = (estimate.fastest + estimate.slowest) / 2
        let fade = GelPlanner.lastLongFade(history, before: workout.day)
        return GelPlanner.input(workout: workout, seconds: seconds, fade: fade).flatMap(GelPlanner.plan)
    }

    func gelPlan(_ plan: PlannedWorkout) -> GelPlan? {
        guard let day = Day(iso: plan.day), day >= currentDay else { return nil }
        let fade = GelPlanner.lastLongFade(history, before: day)
        let isLong = PlannedBriefingBuilder.kind(plan) == .long
        return GelPlanner.input(plan: plan, isLong: isLong, fade: fade).flatMap(GelPlanner.plan)
    }
}
