import GarminAPI
import Insights
import LoopCore

enum TrainerPlannedWorkoutBuilder {
    static func plan(_ workout: TrainerWorkout, estimate: RunTimeRange?) -> PlannedWorkout {
        PlannedWorkout(
            id: 0, day: workout.day.iso, title: workout.title, estimatedSeconds: estimate.map { ($0.fastest + $0.slowest) / 2 }, estimatedMeters: workout.totalMeters,
            steps: TrainerSendBuilder.runSteps(workout).map(step)
        )
    }

    private static func step(_ step: PlannedRunStep) -> PlannedStep {
        switch step {
        case .warmup(let meters, let fastest, let slowest, _):
            PlannedStep(kind: .warmup, meters: meters, target: target(fastest, slowest))
        case .interval(let meters, let fastest, let slowest, _):
            PlannedStep(kind: .active, meters: meters, target: target(fastest, slowest))
        case .recovery(let meters, let fastest, let slowest):
            PlannedStep(kind: .recovery, meters: meters, target: target(fastest, slowest))
        case .rest(let seconds):
            PlannedStep(kind: .rest, seconds: seconds)
        case .cooldown(let meters, let fastest, let slowest, _):
            PlannedStep(kind: .cooldown, meters: meters, target: target(fastest, slowest))
        case .repeated(let times, let steps):
            PlannedStep(kind: .other, repeats: times, children: steps.map(Self.step))
        }
    }

    private static func target(_ fastest: Double?, _ slowest: Double?) -> PlannedTarget? {
        guard let fastest, let slowest, fastest > 0, slowest > 0 else { return nil }
        return .pace(fastest: min(fastest, slowest), slowest: max(fastest, slowest))
    }
}
