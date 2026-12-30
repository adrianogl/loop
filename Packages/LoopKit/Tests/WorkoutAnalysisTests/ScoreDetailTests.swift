import FITReader
import LoopCore
import Testing
@testable import WorkoutAnalysis

@Suite struct ScoreDetailTests {
    private let zones = HeartRateZones(floors: [100, 130, 149, 160, 175], maxHeartRate: 190)

    private func block(
        _ kind: BlockKind = .active, target: StepTarget = .speed(low: 3.9, high: 4.1), status: BlockStatus = .inTarget, seconds: Double = 375, distance: Double = 1_500,
        heartRate: Int? = 166, wind: Double? = nil
    ) -> WorkoutBlock {
        WorkoutBlock(
            kind: kind, ordinal: 1, label: "b", prescribed: PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: distance), target: target), laps: [],
            seconds: seconds, distance: distance, avgSpeed: seconds > 0 ? distance / seconds : nil, avgHeartRate: heartRate, maxHeartRate: nil, dominantZone: nil,
            status: status, windFactor: wind
        )
    }

    private func occurrence(_ id: Int64, _ blocks: [WorkoutBlock]) -> WorkoutOccurrence {
        WorkoutOccurrence(activityId: id, day: Day(year: 2026, month: 12, day: Int(id)), blocks: blocks)
    }

    private func points(_ score: WorkoutScore?, _ part: ScorePart) -> Double {
        score?.items.first { $0.part == part }?.points ?? -1
    }

    @Test func factsRebuildThePoints() {
        let blocks = [
            block(.warmup, target: .open, status: .noTarget, seconds: 600, heartRate: 152), block(), block(status: .slower, seconds: 400), block(status: .incomplete, seconds: 200, distance: 750),
            block(.cooldown, target: .open, status: .noTarget, seconds: 300, heartRate: 140),
        ]
        let detail = scoreDetail(blocks: blocks, zones: zones, previous: [])
        let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])
        let execution = detail.execution.reduce(0) { $0 + $1.weight * $1.credit } / detail.execution.reduce(0) { $0 + $1.weight } * 50
        let intent = detail.intent.filter(\.isInside).reduce(0) { $0 + $1.weight } / detail.intent.reduce(0) { $0 + $1.weight } * 25
        #expect(abs(execution - points(score, .execution)) < 1e-9)
        #expect(abs(intent - points(score, .intent)) < 1e-9)
        #expect(detail.execution.map(\.block) == [1, 2, 3])
        #expect(detail.intent.map(\.block) == [0, 1, 2, 3, 4])
    }

    @Test func limitsFollowTheRuleOfEachPart() {
        let blocks = [block(.warmup, target: .open, status: .noTarget, heartRate: 152), block()]
        let intent = scoreDetail(blocks: blocks, zones: zones, previous: []).intent
        #expect(intent.map(\.maximum) == [148, nil])
        #expect(intent.map(\.minimum) == [nil, 130])
        #expect(intent.map(\.isInside) == [false, true])
    }

    @Test func heartRateTargetsUseTheirOwnRange() {
        let intent = scoreDetail(blocks: [block(target: .heartRateZone(3), heartRate: 155)], zones: zones, previous: []).intent
        #expect(intent.first?.minimum == 149)
        #expect(intent.first?.maximum == 159)
        #expect(heartRateRange(.heartRateBpm(low: 140, high: 0), zones: zones)?.high == nil)
    }

    @Test func efficiencyEndsMatchZeroAndFullPoints() throws {
        let previous = [occurrence(3, [block(heartRate: 170)]), occurrence(10, [block(heartRate: 170)])]
        let fact = try #require(scoreDetail(blocks: [block()], zones: zones, previous: previous).efficiency)
        #expect(abs(fact.usualHeartRate - 170) < 1e-9)
        #expect(abs(170 / fact.zeroPointsHeartRate - 0.95) < 1e-9)
        #expect(abs(170 / fact.fullPointsHeartRate - 1.05) < 1e-9)
        #expect(fact.runs.map(\.activityId) == [3, 10])
        #expect(!fact.isWindAdjusted)
    }

    @Test func slowerRunIsBroughtToTodaysPace() throws {
        let previous = [occurrence(3, [block(seconds: 390, heartRate: 160)])]
        let fact = try #require(scoreDetail(blocks: [block(seconds: 375)], zones: zones, previous: previous).efficiency)
        #expect(abs(fact.runs[0].heartRateAtCurrentPace - 160 * 390 / 375) < 1e-9)
        #expect(abs(fact.usualHeartRate - fact.runs[0].heartRateAtCurrentPace) < 1e-9)
    }

    @Test func windAndMissingHistoryAreReported() {
        let windy = scoreDetail(blocks: [block(wind: 0.02)], zones: zones, previous: [occurrence(3, [block()])])
        #expect(windy.efficiency?.isWindAdjusted == true)
        #expect(scoreDetail(blocks: [block()], zones: zones, previous: []).efficiency == nil)
        #expect(scoreDetail(blocks: [block(heartRate: nil)], zones: zones, previous: [occurrence(3, [block()])]).efficiency == nil)
    }

    @Test func raceCountsKilometersNearTheStrategy() {
        let splits = [240.0, 243, 260].map { block(status: .noTarget, seconds: $0, distance: 1_000) }
        let input = RaceScoreInput(raceDistance: 3_000, targetSeconds: 720, distance: 3_000, seconds: 743)
        let race = scoreRaceDetail(input, blocks: splits, splits: splits, previous: []).race
        #expect(race?.kilometersNearStrategy == 2)
        #expect(race?.kilometers == 3)
        #expect(race?.targetPace == 240)
    }
}
