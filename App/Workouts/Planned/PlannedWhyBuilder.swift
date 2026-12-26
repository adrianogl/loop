import GarminAPI
import Insights

enum PlannedWhyBuilder {
    static func trainerWorkout(plan: PlannedWorkout, records: [String: TrainerSentRecord], workout: TrainerWorkout?) -> TrainerWorkout? {
        guard let record = records[TrainerSendConstants.runKeyPrefix + plan.day], record.kind == .run, record.workoutId == plan.id,
              let workout, workout.day.iso == plan.day else { return nil }
        return workout
    }
}
