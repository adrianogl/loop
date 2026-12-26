import GarminAPI
import LoopCore

private typealias C = TrainerDifficultyConstants

extension TrainerDifficulty {
    public static func planned(_ plan: PlannedWorkout, paces: TrainerPaces?, bands: [TrainerZoneBand], fallback: PaceBand?) -> TrainerWorkoutDifficulty? {
        var minutes = Array(repeating: 0.0, count: C.zoneWeights.count)
        for group in plan.steps {
            for step in group.flattened {
                let isPause = step.kind == .rest || step.kind == .recovery
                let part = PlannedTimeEstimate.part(step)
                if part == .open {
                    guard isPause else { return nil }
                    continue
                }
                guard let zone = isPause ? C.untargetedZone : zone(step, isAcceleration: group.isAccelerations, paces: paces, bands: bands),
                      let range = RunTimeEstimate.total([part], fallback: fallback) else { return nil }
                minutes[min(max(zone, 1), minutes.count) - 1] += (range.fastest + range.slowest) / 2 / C.secondsPerMinute
            }
        }
        let load = TrainerLoad(zoneMinutes: minutes)
        guard load.totalMinutes > 0 else { return nil }
        return TrainerWorkoutDifficulty(planned: load, plannedScore: workoutScore(load.value))
    }

    private static func zone(_ step: PlannedStep, isAcceleration: Bool, paces: TrainerPaces?, bands: [TrainerZoneBand]) -> Int? {
        if step.target == nil, step.kind == .active || step.kind == .other { return isAcceleration ? TrainerZonesConstants.fast : nil }
        return TrainerZones.zone(planned: step, paces: paces, bands: bands)
    }
}
