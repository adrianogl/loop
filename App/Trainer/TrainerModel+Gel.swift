import GarminAPI
import Insights
import LoopCore

extension TrainerModel {
    func gelPlan(_ workout: TrainerWorkout, run: TrainerRun?, grams: Int) -> GelPlan? {
        guard run == nil, workout.day >= currentDay, let estimate = timeEstimate(workout) else { return nil }
        let seconds = (estimate.fastest + estimate.slowest) / 2
        let fade = GelPlanner.lastLongFade(history, before: workout.day)
        return GelPlanner.input(workout: workout, seconds: seconds, fade: fade, gramsPerGel: grams).flatMap(GelPlanner.plan)
    }

    func gelPlan(_ plan: PlannedWorkout, grams: Int) -> GelPlan? {
        if let row = loopRow(for: plan) { return gelPlan(coursed(row.workout), run: row.run, grams: grams) }
        guard let day = Day(iso: plan.day), day >= currentDay else { return nil }
        let fade = GelPlanner.lastLongFade(history, before: day)
        let isLong = PlannedBriefingBuilder.kind(plan) == .long
        return GelPlanner.input(plan: plan, isLong: isLong, fade: fade, gramsPerGel: grams).flatMap(GelPlanner.plan)
    }
}
