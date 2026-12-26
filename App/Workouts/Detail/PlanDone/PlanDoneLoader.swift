import Insights
import LoopCore
import SwiftData

@MainActor
enum PlanDoneLoader {
    static func table(_ model: WorkoutDetailModel, plan: PlanDonePlan, easyBand: PaceBand?, context: ModelContext, today: Day = .today()) -> PlanDoneTable? {
        guard model.hasPrescription, !model.isFreeRun, let done = model.planDoneFacts, let day = model.localDay.flatMap(Day.init(iso:)) else { return nil }
        return PlanDoneBuilder.table(forecast(plan, day: day, easyBand: easyBand, context: context, today: today), done: done)
    }

    private static func forecast(_ plan: PlanDonePlan, day: Day, easyBand: PaceBand?, context: ModelContext, today: Day) -> PlannedForecast {
        switch plan {
        case .garmin(let plan):
            return PlannedBriefingLoader.forecast(plan: plan, day: day, context: context, goalDay: today, easyBand: easyBand)
        case .trainer(let workout):
            let estimate = TrainerEngine.timeEstimate(workout, fallback: easyBand)
            return PlannedBriefingLoader.forecast(
                plan: TrainerPlannedWorkoutBuilder.plan(workout, estimate: estimate), day: day, context: context, goalDay: today, easyBand: easyBand, time: estimate
            )
        }
    }
}
