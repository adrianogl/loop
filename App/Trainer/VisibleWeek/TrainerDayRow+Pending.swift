import Insights

extension TrainerDayRow {
    var hasPendingRun: Bool {
        hosted == nil && workout.kind != .off && (status == .planned || status == .today)
    }

    var pendingStrength: [TrainerStrengthLine] {
        strength.filter { !$0.isDone }
    }
}
