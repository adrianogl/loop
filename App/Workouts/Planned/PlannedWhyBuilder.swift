import GarminAPI
import Insights

enum PlannedWhyBuilder {
    static func why(plan: PlannedWorkout, records: [String: TrainerSentRecord], workout: TrainerWorkout?) -> PlannedWhy? {
        guard let record = records[TrainerSendConstants.runKeyPrefix + plan.day], record.kind == .run, record.workoutId == plan.id,
              let workout, workout.day.iso == plan.day else { return nil }
        let rationale = workout.rationale.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rationale.isEmpty else { return nil }
        return PlannedWhy(rationale: rationale, methodLine: workout.method.map(TrainerText.methodLine))
    }
}
