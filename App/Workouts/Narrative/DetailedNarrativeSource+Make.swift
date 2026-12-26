import Insights
import LoopCore
import Storage

extension DetailedNarrativeSource {
    static func local(analysis: DetailedAnalysis, record: ActivityRecord, history: [ActivityRecord], daily: DailyRecord?, goals: [GoalRecord]) -> DetailedNarrativeSource {
        let blocks = analysis.work.map { DetailedBlockBuilder.blocks($0.blocks) } ?? []
        return DetailedNarrativeSource(
            analysis: analysis, blocks: blocks,
            climb: record.elevationGain ?? analysis.splits.reduce(0) { $0 + $1.climb },
            temperature: record.runWeather?.temperature, score: record.scoreValue, readiness: daily?.readinessScore,
            compared: compared(analysis, record: record, history: history), averages: analysis.compared.isEmpty ? nil : analysis.comparison,
            longestGainKilometers: longestGain(analysis), weekLoad: analysis.weekLoad, goals: timeGoals(goals),
            effect: WorkoutDetailModel.effect(record), seconds: WorkoutListModel.movingSeconds(record),
            purpose: DetailedPurpose.text(
                kind: analysis.kind, name: record.workoutName ?? record.name, repeatMeters: blocks.filter { $0.role == .series && $0.reps.count > 1 }.max { $0.meters < $1.meters }.map { $0.meters / Double($0.reps.count) }
            )
        )
    }

    static func make(analysis: DetailedAnalysis, record: ActivityRecord, history: [ActivityRecord], daily: DailyRecord?, goals: [GoalRecord], watch: WatchKind?) -> DetailedNarrativeSource {
        func canCompare(_ activityIds: [Int64]) -> Bool { DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: activityIds) }
        let day = analysis.current.day
        let shared = NarrativeSharing.history(records: history, daily: daily.map { [$0] } ?? [], watch: watch)
        let similar = analysis.similar.map(\.activityId)
        var source = local(analysis: analysis, record: record, history: history, daily: daily, goals: goals)
        if !shared.scores { source.score = nil }
        if history.contains(where: { HealthActivityId.isHealth($0.activityId) }) || !shared.sharesReadiness(from: day, to: day) { source.readiness = nil }
        if !canCompare(similar) { source.averages = nil }
        if !canCompare(similar + source.compared.map(\.activityId)) { source.compared = [] }
        if !canCompare(analysis.sameKind.map(\.activityId)) { source.longestGainKilometers = nil }
        if !canCompare(analysis.weekLoad?.activityIds ?? []) { source.weekLoad = nil }
        return source
    }

    private static func longestGain(_ analysis: DetailedAnalysis) -> Double? {
        guard analysis.work == nil, analysis.sameKind.count > 1, let longest = analysis.sameKind.map(\.kilometers).max() else { return nil }
        let tenths = ((analysis.current.kilometers - longest) * 10).rounded()
        return tenths >= 1 ? tenths / 10 : nil
    }
}
