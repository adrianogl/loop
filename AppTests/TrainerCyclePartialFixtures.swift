import Insights
import LoopCore

enum TrainerCyclePartialFixtures {
    static let week = Day(iso: "2027-01-04")!

    static let onTrack = TrainerCyclePartial(
        week: week, number: 4, weeks: 12, focus: .performance, volumeShare: 0.96, quality: TrainerCycleCount(done: 7, total: 8), hasVo2: true,
        runs: TrainerCycleCount(done: 23, total: 24), thresholdHeartRate: TrainerCycleTrend(before: 166, now: 164), predictionMeters: 10_000,
        prediction: TrainerCycleTrend(before: 2_438, now: 2_426), readiness: TrainerCycleTrend(before: 70, now: 71), extraLightWeeks: 0, nextReviewWeek: 8
    )

    static let adjust = TrainerCyclePartial(
        week: week, number: 8, weeks: 12, focus: .performance, volumeShare: 0.81, quality: TrainerCycleCount(done: 5, total: 8), hasVo2: true,
        runs: TrainerCycleCount(done: 20, total: 24), thresholdHeartRate: TrainerCycleTrend(before: 164, now: 164), predictionMeters: 10_000,
        prediction: TrainerCycleTrend(before: 2_426, now: 2_426), readiness: TrainerCycleTrend(before: 71, now: 64), extraLightWeeks: 1,
        suggestion: .peak(from: 85_000, to: 76_000), startWeek: 9, nextReviewWeek: 12
    )

    static let changeFocus = TrainerCyclePartial(
        week: week, number: 8, weeks: 12, focus: .speed, volumeShare: 0.97, quality: TrainerCycleCount(done: 6, total: 6), hasVo2: true,
        runs: TrainerCycleCount(done: 24, total: 24), predictionMeters: 5_000, prediction: TrainerCycleTrend(before: 1_174, now: 1_174),
        readiness: TrainerCycleTrend(before: 70, now: 70), extraLightWeeks: 0, suggestion: .focus(from: .speed, to: .performance), startWeek: 9, nextReviewWeek: 12
    )

    static var applied: TrainerCyclePartial {
        var partial = adjust
        partial.suggestion = nil
        partial.choice = TrainerCycleChoice(week: week, suggestion: .peak(from: 85_000, to: 76_000), accepted: true, from: week.adding(days: 7))
        return partial
    }

    static var all: [(String, TrainerCyclePartial)] {
        [("no-caminho", onTrack), ("ajuste", adjust), ("troca", changeFocus), ("aplicada", applied)]
    }
}
