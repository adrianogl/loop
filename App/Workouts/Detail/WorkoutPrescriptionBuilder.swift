import Insights

enum WorkoutPrescriptionBuilder {
    static func workout(row: TrainerDayRow?, activityId: Int64, isRun: Bool) -> TrainerWorkout? {
        guard isRun, let row, row.run?.activityId == activityId, row.workout.kind != .off else { return nil }
        return row.workout
    }

    static func plannedRow(_ dayRow: TrainerDayRow?, row: (String) -> TrainerDayRow?) -> TrainerDayRow? {
        guard let hosted = dayRow?.hosted else { return dayRow }
        return row(hosted.day.iso)
    }
}
