import GarminAPI
import Insights
import LoopCore

struct PlannedRunPageData {
    let title: String
    let summary: String?
    let origin: String
    let difficulty: TrainerWorkoutDifficulty?
    let numbers: [DSStatItem]
    let bars: [TrainerShapeBar]
    let stages: [TrainerStageRow]
    let stridesNote: String?
    let reason: TrainerReason
    let method: TrainerMethod?
}

struct PlannedRunPageInput {
    let plan: PlannedWorkout
    let today: Day
    let zones: PlanZones
    let easyBand: PaceBand?
    var trainer: PlannedTrainerDay?
}

struct PlannedTrainerDay {
    let reason: TrainerReason
    let method: TrainerMethod?
    let difficulty: TrainerWorkoutDifficulty?
    var name: String? = nil
    var workName: String? = nil
    var caption: String? = nil
}
