import FITReader
import Insights
import LoopCore
import WorkoutAnalysis
@testable import loop

enum WorkoutFeedbackFixtures {
    static let day = Day(iso: "2026-03-10")!
    static let previousDay = Day(iso: "2026-03-03")!
    static let repTarget = pace(230, 236)
    static let shortTarget = pace(220, 226)

    static func pace(_ fast: Double, _ slow: Double) -> StepTarget {
        .speed(low: 1_000 / slow, high: 1_000 / fast)
    }

    static func block(
        _ label: String, ordinal: Int, meters: Double, done: Double? = nil, pace: Double, target: StepTarget, heartRate: Int = 160, zone: Int = 4, status: BlockStatus
    ) -> WorkoutBlock {
        let distance = done ?? meters
        return WorkoutBlock(
            kind: .active, ordinal: ordinal, label: "\(label) \(ordinal)",
            prescribed: PrescribedStep(index: ordinal, intensity: .active, duration: .distance(meters: meters), target: target),
            laps: [], seconds: distance / 1_000 * pace, distance: distance, avgSpeed: distance > 0 ? 1_000 / pace : nil, avgHeartRate: heartRate,
            maxHeartRate: heartRate + 8, dominantZone: zone, status: status
        )
    }

    static func series(_ paces: [Double], meters: Double, target: StepTarget, from: Int = 1, heartRate: Int = 160) -> [WorkoutBlock] {
        guard case let .speed(low, high) = target else { return [] }
        return paces.enumerated().map { index, value in
            let status: BlockStatus = value < (1_000 / high).rounded() ? .faster : value > (1_000 / low).rounded() ? .slower : .inTarget
            return block("Tiro", ordinal: from + index, meters: meters, pace: value, target: target, heartRate: heartRate, status: status)
        }
    }

    static func strideRecovery(strides: Bool = true) -> [WorkoutBlock] {
        let stride = WorkoutBlock(
            kind: .active, ordinal: 1, label: "Stride 1",
            prescribed: PrescribedStep(index: 90, intensity: .active, duration: .distance(meters: 100), target: shortTarget),
            laps: [], seconds: 22, distance: 100, avgSpeed: 1_000 / 220, avgHeartRate: 140, maxHeartRate: 155, dominantZone: 2, status: .inTarget, strides: strides
        )
        let walk = WorkoutBlock(
            kind: .recovery, ordinal: 1, label: "Volta do stride 1",
            prescribed: PrescribedStep(index: 91, intensity: .rest, duration: .time(seconds: 60), target: .open),
            laps: [], seconds: 60, distance: 60, avgSpeed: 1, avgHeartRate: 120, maxHeartRate: 150, dominantZone: 1, status: .noTarget, strides: strides
        )
        return [stride, walk]
    }

    static let twoSeries = series([226, 232, 233, 234, 232, 233, 234, 232, 227, 233, 228, 226], meters: 400, target: repTarget)
        + series([217, 224, 223], meters: 200, target: shortTarget, from: 13)

    static func context(next: TrainerWorkout? = nil, today: Day = day, score: Int? = nil, reason: ScoreReason? = nil, temperature: Double? = nil) -> WorkoutFeedbackContext {
        WorkoutFeedbackContext(
            score: score.map { WorkoutScore(value: $0, items: [ScoreItem(part: .cost, points: 0, maximum: 25, reason: reason)]) },
            previousDay: previousDay, temperature: temperature, day: day, today: today, next: next
        )
    }

    static func planned(_ kind: TrainerDayKind, kilometers: Double, daysAhead: Int = 1) -> TrainerWorkout {
        TrainerWorkout(day: day.adding(days: daysAhead), kind: kind, title: "", totalMeters: kilometers * 1_000, steps: [], rationale: "")
    }

    static func summary(
        _ blocks: [WorkoutBlock], readiness: Int? = nil, ratio: Double? = nil, previous: [WorkoutBlock]? = nil, day: DayCondition? = nil,
        extra: [Finding] = [], name: String? = nil, context: WorkoutFeedbackContext = context()
    ) -> WorkoutAnalysisSummary {
        var assessment = assess(blocks, context: AssessmentContext(readinessScore: readiness, acuteChronic: ratio, previous: previous.map { [$0] } ?? [], day: day))
        assessment.attention += extra
        return WorkoutFeedback.summary(assessment: assessment, blocks: blocks, workoutName: name, context: context)
    }
}
