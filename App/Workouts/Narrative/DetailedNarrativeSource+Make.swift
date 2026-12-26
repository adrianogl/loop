import Insights
import LoopCore
import Storage

extension DetailedNarrativeSource {
    static func make(analysis: DetailedAnalysis, record: ActivityRecord, history: [ActivityRecord], daily: DailyRecord?, goals: [GoalRecord], watch: WatchKind?) -> DetailedNarrativeSource {
        let sendsScores = DetailedNarrativePrivacy.canSendDailyScores(watch: watch, activityIds: history.map(\.activityId))
        let compares = !analysis.compared.isEmpty && DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: analysis.similar.map(\.activityId))
        return DetailedNarrativeSource(
            analysis: analysis, blocks: analysis.work.map { DetailedBlockBuilder.blocks($0.blocks) } ?? [],
            climb: record.elevationGain ?? analysis.splits.reduce(0) { $0 + $1.climb },
            temperature: record.runWeather?.temperature, score: sendsScores ? record.scoreValue : nil, readiness: sendsScores ? daily.flatMap { DetailedNarrativePrivacy.canSendReadiness($0) ? $0.readinessScore : nil } : nil,
            previous: compares ? analysis.compared.last : nil,
            longestGainKilometers: longestGain(analysis, watch: watch),
            earlier: earlier(analysis, history: history, watch: watch),
            weekLoad: analysis.weekLoad.flatMap { DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: $0.activityIds) ? $0 : nil },
            goals: timeGoals(goals)
        )
    }

    private static func longestGain(_ analysis: DetailedAnalysis, watch: WatchKind?) -> Double? {
        guard analysis.work == nil, analysis.sameKind.count > 1, let longest = analysis.sameKind.map(\.kilometers).max(),
              DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: analysis.sameKind.map(\.activityId)) else { return nil }
        let tenths = ((analysis.current.kilometers - longest) * 10).rounded()
        return tenths >= 1 ? tenths / 10 : nil
    }
}
