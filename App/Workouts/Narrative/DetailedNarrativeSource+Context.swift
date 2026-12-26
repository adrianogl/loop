import Foundation
import Insights
import LoopCore
import Storage
import WorkoutAnalysis

extension DetailedNarrativeSource {
    private typealias C = DetailedNarrativeFactsConstants

    static func earlier(_ analysis: DetailedAnalysis, history: [ActivityRecord], watch: WatchKind?) -> [DetailedEarlierRun] {
        let previous = analysis.compared.last?.activityId
        let outliers = Set(analysis.similar.filter(\.isOutlier).map(\.activityId))
        let chosen = analysis.sameKind.filter { $0.activityId != previous && !outliers.contains($0.activityId) }.prefix(C.maxEarlier)
        guard DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: chosen.map(\.activityId) + [previous].compactMap { $0 }) else { return [] }
        return chosen.compactMap { run in history.first { $0.activityId == run.activityId }.flatMap { earlier(run, record: $0, analysis: analysis) } }
    }

    static func timeGoals(_ goals: [GoalRecord]) -> [DetailedTimeGoal] {
        goals.filter { $0.goalKind == .time && $0.distanceKm > 0 }
            .compactMap { goal in goal.targetSeconds.map { DetailedTimeGoal(kilometers: goal.distanceKm, pace: $0 / goal.distanceKm) } }
            .prefix(C.maxGoals)
            .map { $0 }
    }

    private static func earlier(_ run: DetailedKindRun, record: ActivityRecord, analysis: DetailedAnalysis) -> DetailedEarlierRun? {
        let work = blockWork(record)
        let series = work.map { DetailedBlockBuilder.blocks($0.blocks).filter { $0.role == .series }.map(\.title) } ?? []
        guard let pace = work?.paceSeconds ?? wholePace(record) else { return nil }
        return DetailedEarlierRun(
            daysBefore: run.day.days(until: analysis.current.day),
            format: series.isEmpty ? String(format: C.earlierDistanceFormat, TodayText.decimal(run.kilometers, fractionDigits: 1)) : series.joined(separator: C.earlierSeriesSeparator),
            pace: pace, isOtherFormat: !analysis.similar.contains { $0.activityId == run.activityId }
        )
    }

    private static func wholePace(_ record: ActivityRecord) -> Double? {
        guard let seconds = record.movingDuration ?? record.duration, let meters = record.distance, seconds > 0, meters > 0 else { return nil }
        return seconds * WorkoutConstants.metersPerKilometer / meters
    }
}
