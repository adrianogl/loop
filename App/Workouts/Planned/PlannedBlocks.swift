import FITReader
import GarminAPI
import Storage
import WorkoutAnalysis

enum PlannedBlocks {
    static func isHeartRateComparable(_ plan: PlannedWorkout, _ record: ActivityRecord) -> Bool {
        guard let structure = WorkoutAnalysisContext.structure(record), hasPrescription(structure) else {
            return PlannedBriefingBuilder.kind(plan) != .intervals
        }
        return WorkoutAnalysis.isHeartRateComparable(blocks(plan), buildBlocks(structure, zones: nil))
    }

    static func blocks(_ plan: PlannedWorkout) -> [WorkoutBlock] {
        plan.steps.filter { !$0.isAccelerations }.flatMap(\.flattened).enumerated().map { index, step in
            WorkoutBlock(
                kind: kind(step.kind), ordinal: index + 1, label: "",
                prescribed: PrescribedStep(index: index, intensity: .active, duration: duration(step), target: .open),
                laps: [], seconds: step.seconds ?? 0, distance: meters(step),
                avgSpeed: nil, avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: .noTarget
            )
        }
    }

    private static func kind(_ kind: PlannedStepKind) -> BlockKind {
        switch kind {
        case .warmup: .warmup
        case .active, .other: .active
        case .recovery, .rest: .recovery
        case .cooldown: .cooldown
        }
    }

    private static func duration(_ step: PlannedStep) -> StepDuration {
        if let meters = step.meters { return .distance(meters: meters) }
        return step.seconds.map { .time(seconds: $0) } ?? .open
    }

    private static func meters(_ step: PlannedStep) -> Double {
        if let meters = step.meters { return meters }
        guard let seconds = step.seconds, case let .pace(fastest, slowest)? = step.target, fastest + slowest > 0 else { return 0 }
        return seconds / ((fastest + slowest) / 2) * WorkoutConstants.metersPerKilometer
    }
}
