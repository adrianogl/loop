import GarminAPI
import LoopCore

extension TrainerModel {
    func loopRow(for plan: PlannedWorkout, store: TrainerSendStore = TrainerSendStore()) -> TrainerDayRow? {
        guard let row = visibleRow(for: plan.day),
              PlannedWhyBuilder.trainerWorkout(plan: plan, records: store.records(), workout: row.workout) != nil else { return nil }
        return row
    }

    func prescribedSource(_ source: TodayWorkoutSource?, store: TrainerSendStore = TrainerSendStore()) -> TodayWorkoutSource? {
        guard case .garmin(let plan)? = source, let row = loopRow(for: plan, store: store) else { return source }
        return .garmin(TrainerPlannedWorkoutBuilder.plan(row.workout, estimate: nil))
    }
}
