import Insights
import LoopCore

struct TrainerDayBriefing {
    let day: Day
    let briefing: PlannedBriefing
    let chat: WorkoutChatContext
    let chatId: Int64
}

struct TrainerDayBriefingRequest: Equatable {
    let workout: TrainerWorkout
    let course: ResolvedCourse?
    let canChange: Bool
    let week: [TrainerWorkout]
    let easyBand: PaceBand?
    let weeklyGoalKm: Int
    let dataToken: SyncDataToken
}
