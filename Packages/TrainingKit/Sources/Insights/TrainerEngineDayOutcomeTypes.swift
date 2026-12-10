import TrainingCore

public struct TrainerDayOutcome: Sendable, Equatable {
    public let status: TrainerDayStatus
    public let run: TrainerRun?
    public let hosted: TrainerWorkout?

    public init(status: TrainerDayStatus, run: TrainerRun?, hosted: TrainerWorkout?) {
        self.status = status
        self.run = run
        self.hosted = hosted
    }
}
