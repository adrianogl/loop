import FITReader
import LoopCore
import WorkoutAnalysis
@testable import loop

struct ScoreDetailCase {
    var blocks: [WorkoutBlock]
    var previous: [WorkoutOccurrence] = []
    var race: RaceScoreInput?
    var workoutName: String? = "Limiar 9 km"
}

enum ScoreDetailFixtures {
    static let zones = HeartRateZones(floors: [110, 130, 149, 160, 175], maxHeartRate: 190)

    static func block(
        _ kind: BlockKind = .active, meters: Double, pace: Double, heartRate: Int?, target: ClosedRange<Double>? = nil, status: BlockStatus = .inTarget, planned: Double? = nil,
        step: StepTarget? = nil, wind: Double? = nil
    ) -> WorkoutBlock {
        let seconds = meters / 1_000 * pace
        let stepTarget = step ?? target.map { .speed(low: 1_000 / $0.upperBound, high: 1_000 / $0.lowerBound) } ?? .open
        return WorkoutBlock(
            kind: kind, ordinal: 1, label: "Bloco 1",
            prescribed: PrescribedStep(index: 1, intensity: kind == .active ? .active : .warmup, duration: .distance(meters: planned ?? meters), target: stepTarget), laps: [],
            seconds: seconds, distance: meters, avgSpeed: seconds > 0 ? meters / seconds : nil, avgHeartRate: heartRate, maxHeartRate: nil, dominantZone: nil,
            status: target == nil && step == nil ? .noTarget : status, windFactor: wind
        )
    }

    static func occurrence(_ id: Int64, day: Int, _ blocks: [WorkoutBlock]) -> WorkoutOccurrence {
        WorkoutOccurrence(activityId: id, day: Day(year: 2026, month: 12, day: day), blocks: blocks)
    }

    private static func easy(_ pace: Double, _ heartRate: Int) -> [WorkoutBlock] { [block(meters: 10_000, pace: pace, heartRate: heartRate, target: 310 ... 340)] }

    static let usual = ScoreDetailCase(blocks: easy(320, 142), previous: [
        occurrence(4, day: 22, easy(324, 141)), occurrence(3, day: 15, easy(318, 143)), occurrence(2, day: 8, easy(325, 139)), occurrence(1, day: 1, easy(315, 144)),
    ], workoutName: "Rodagem 10 km")

    static let perfect = ScoreDetailCase(blocks: easy(320, 142), previous: [occurrence(1, day: 1, easy(320, 152))])

    private static func threshold(_ paces: [Double], heartRate: Int) -> [WorkoutBlock] {
        [block(.warmup, meters: 2_000, pace: 340, heartRate: 138)]
            + paces.map { block(meters: 1_500, pace: $0, heartRate: heartRate, target: 248 ... 255, status: $0 > 255 ? .slower : .inTarget) }
            + [block(.cooldown, meters: 1_000, pace: 345, heartRate: 145)]
    }

    static let oneSlow = ScoreDetailCase(blocks: threshold([252, 251, 253, 260], heartRate: 166), previous: [
        occurrence(2, day: 17, threshold([256, 256, 256, 256], heartRate: 168)), occurrence(1, day: 3, threshold([257, 257, 257, 257], heartRate: 168)),
    ])

    static let firstTime = ScoreDetailCase(blocks: [
        block(meters: 4_000, pace: 326, heartRate: 139, target: 320 ... 330), block(meters: 4_000, pace: 306, heartRate: 151, target: 300 ... 310),
        block(meters: 4_000, pace: 286, heartRate: 163, target: 280 ... 290),
    ])

    static let repeats = ScoreDetailCase(blocks: [block(.warmup, meters: 2_000, pace: 340, heartRate: 152)] + (1 ... 10).map {
        block(meters: 400, pace: $0 == 7 ? 245 : 230, heartRate: 168, target: 225 ... 235, status: $0 == 7 ? .slower : .inTarget)
    } + [block(.cooldown, meters: 1_000, pace: 345, heartRate: 145)])

    static let race: ScoreDetailCase = {
        let kilometers = (0 ..< 10).map { block(meters: 1_000, pace: $0 < 8 ? 242 : 252, heartRate: 172) }
        return ScoreDetailCase(
            blocks: kilometers, previous: [occurrence(1, day: 1, (0 ..< 10).map { _ in block(meters: 1_000, pace: 250, heartRate: 172) })],
            race: RaceScoreInput(raceDistance: 10_000, targetSeconds: 2_400, distance: 10_000, seconds: 2_440)
        )
    }()

    static func score(_ item: ScoreDetailCase) -> WorkoutScore? {
        item.race.map { scoreRace($0, blocks: item.blocks, splits: item.blocks, previous: item.previous) }
            ?? scoreWorkout(blocks: item.blocks, zones: zones, previous: item.previous)
    }

    static func card(_ item: ScoreDetailCase) -> ScoreCardData {
        let detail = item.race.map { scoreRaceDetail($0, blocks: item.blocks, splits: item.blocks, previous: item.previous) }
            ?? scoreDetail(blocks: item.blocks, zones: zones, previous: item.previous)
        return ScoreDetailText.card(score(item) ?? WorkoutScore(value: 0, items: []), detail: detail, blocks: item.blocks, zones: zones, workoutName: item.workoutName)
    }
}
