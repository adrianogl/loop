import Insights
import LoopCore

struct TrainerDayReview {
    let day: Day
    let table: PlanDoneTable
    let briefing: PlannedBriefing
}

struct TrainerDayReviewRequest: Equatable {
    let workout: TrainerWorkout
    let run: TrainerRun
    let easyBand: PaceBand?
    let dataToken: SyncDataToken
}
