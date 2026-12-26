import GarminAPI
import Insights

enum PlanDoneSource {
    static func plan(trainer: TrainerWorkout?, garmin: PlannedWorkout?, checkedGarmin: Bool, workoutName: String?) -> PlanDonePlan? {
        if let trainer, isFromTrainer(trainer, workoutName: workoutName) { return .trainer(trainer) }
        if let garmin { return .garmin(garmin) }
        return checkedGarmin ? trainer.map(PlanDonePlan.trainer) : nil
    }

    static func isFromTrainer(_ workout: TrainerWorkout, workoutName: String?) -> Bool {
        guard let workoutName, !workoutName.isEmpty else { return true }
        return PlannedBriefingBuilder.similarityKey(workoutName) == PlannedBriefingBuilder.similarityKey(workout.title)
    }
}
