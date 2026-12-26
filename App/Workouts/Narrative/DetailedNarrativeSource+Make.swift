import Insights
import LoopCore
import Storage

extension DetailedNarrativeSource {
    static func make(analysis: DetailedAnalysis, record: ActivityRecord, runs: [Int64], daily: DailyRecord?, watch: WatchKind?) -> DetailedNarrativeSource {
        let sendsScores = DetailedNarrativePrivacy.canSendDailyScores(watch: watch, activityIds: runs)
        let compares = !analysis.compared.isEmpty && DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: analysis.similar.map(\.activityId))
        return DetailedNarrativeSource(
            analysis: analysis, blocks: analysis.work.map { DetailedBlockBuilder.blocks($0.blocks) } ?? [],
            climb: record.elevationGain ?? analysis.splits.reduce(0) { $0 + $1.climb },
            temperature: record.runWeather?.temperature, score: sendsScores ? record.scoreValue : nil, readiness: sendsScores ? daily.flatMap { DetailedNarrativePrivacy.canSendReadiness($0) ? $0.readinessScore : nil } : nil,
            previous: compares ? analysis.compared.last : nil,
            longestGainKilometers: longestGain(analysis, watch: watch)
        )
    }

    private static func longestGain(_ analysis: DetailedAnalysis, watch: WatchKind?) -> Double? {
        guard analysis.work == nil, analysis.sameKind.count > 1, let longest = analysis.sameKind.map(\.kilometers).max(),
              DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: analysis.sameKind.map(\.activityId)) else { return nil }
        let tenths = ((analysis.current.kilometers - longest) * 10).rounded()
        return tenths >= 1 ? tenths / 10 : nil
    }
}
