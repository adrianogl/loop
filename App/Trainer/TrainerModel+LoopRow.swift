import GarminAPI
import LoopCore

extension TrainerModel {
    func loopRow(for plan: PlannedWorkout, store: TrainerSendStore = TrainerSendStore()) -> TrainerDayRow? {
        guard let row = visibleRow(for: plan.day),
              PlannedWhyBuilder.trainerWorkout(plan: plan, records: store.records(), workout: row.workout) != nil else { return nil }
        return row
    }
}
