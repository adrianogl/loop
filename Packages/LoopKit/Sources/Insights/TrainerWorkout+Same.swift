extension TrainerWorkout {
    public func isSameWorkout(as other: TrainerWorkout) -> Bool {
        kind == other.kind && title == other.title && totalMeters == other.totalMeters
    }
}
