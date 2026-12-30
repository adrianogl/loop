import FITReader
import LoopCore

public func scoreDetail(blocks: [WorkoutBlock], zones: HeartRateZones?, previous: [WorkoutOccurrence], course: CourseAdjustment? = nil) -> ScoreDetail {
    ScoreDetail(
        execution: executionFacts(executedBlocks(blocks, course: course)),
        intent: zones.map { intentFacts(blocks, zones: $0) } ?? [],
        efficiency: efficiencyFact(blocks, previous: previous)
    )
}

public func scoreRaceDetail(_ race: RaceScoreInput, blocks: [WorkoutBlock], splits: [WorkoutBlock], previous: [WorkoutOccurrence]) -> ScoreDetail {
    let checks = strategyChecks(race, splits: splits)
    return ScoreDetail(
        efficiency: efficiencyFact(blocks, previous: previous),
        race: ScoreRaceFact(
            targetPace: race.targetPace, pace: racePace(race), kilometersNearStrategy: checks.filter { $0 }.count, kilometers: checks.count
        )
    )
}

func efficiencyFact(_ blocks: [WorkoutBlock], previous: [WorkoutOccurrence]) -> ScoreEfficiencyFact? {
    typealias C = AnalysisConstants
    guard let current = efficiencyParts(blocks), current.speed > 0, current.heartRate > 0 else { return nil }
    let compared = previous.compactMap { occurrence in
        efficiencyParts(occurrence.blocks).flatMap { $0.speed > 0 && $0.heartRate > 0 ? (occurrence: occurrence, parts: $0) : nil }
    }
    guard !compared.isEmpty else { return nil }
    let usual = current.speed / sortedMedian(compared.map { $0.parts.speed / $0.parts.heartRate }.sorted())
    return ScoreEfficiencyFact(
        pace: C.metersPerKilometer / current.speed,
        heartRate: current.heartRate,
        usualHeartRate: usual,
        zeroPointsHeartRate: usual / (1 - C.costSaturation),
        fullPointsHeartRate: usual / (1 + C.costSaturation),
        isWindAdjusted: ([blocks] + compared.map(\.occurrence.blocks)).contains { $0.contains { $0.conditionsFactor != 0 } },
        runs: compared.map { pair in
            ScoreEfficiencyRun(
                activityId: pair.occurrence.activityId,
                day: pair.occurrence.day,
                pace: C.metersPerKilometer / pair.parts.speed,
                heartRate: pair.parts.heartRate,
                heartRateAtCurrentPace: current.speed / pair.parts.speed * pair.parts.heartRate
            )
        }
    )
}
