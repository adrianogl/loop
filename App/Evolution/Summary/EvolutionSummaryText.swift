import Foundation
import Insights
import Narrative

enum EvolutionSummaryText {
    typealias C = EvolutionSummaryConstants

    static func headlinePrimary(_ verdictTitle: String) -> String {
        verdictTitle.hasSuffix(".") ? verdictTitle : verdictTitle + "."
    }

    static func shortChange(kind: MetricKind, stats: MetricStats) -> (text: String, trend: IndicatorTrend)? {
        guard let change = stats.change, let phrase = EvolutionText.change(kind: kind, stats: stats) else { return nil }
        let format = EvolutionConstants.metricFormats[kind]
        let text: String
        switch format {
        case .pace, .duration:
            let seconds = abs(change).rounded()
            text = seconds < EvolutionConstants.secondsPerMinute ? "\(Int(seconds))\(EvolutionConstants.nonBreakingSpace)s" : WorkoutListModel.clockText(seconds)
        case .number(let decimals, _):
            text = TodayText.decimal(abs(change), fractionDigits: decimals)
        case nil:
            return nil
        }
        return (text, phrase.trend)
    }

    static func predictionKinds(data: [MetricKind: MetricCardData], goalKm: Double?) -> [MetricKind] {
        C.predictionKinds.filter { kind in
            guard data[kind]?.stats.current != nil, let meters = kind.predictionMeters else { return false }
            guard let goalKm else { return true }
            return abs(meters / 1_000 - goalKm) / goalKm > C.goalDistanceTolerance
        }
    }

    static func achievementsValue(board: PlanBadgeBoard?, challenge: PhaseChallenge?) -> String? {
        var parts: [String] = []
        if let board { parts.append(String(format: C.achievementsFormat, board.earnedCount, board.badges.count)) }
        if let challenge {
            let done = challenge.ticks.filter { $0.state == .done }.count
            parts.append(String(format: C.challengeFormat, done, challenge.ticks.count))
        }
        return parts.isEmpty ? nil : parts.joined(separator: C.joiner)
    }

    static func strengthValue(perWeek: Double) -> String {
        String(format: C.strengthPerWeekFormat, TodayText.decimal(perWeek, fractionDigits: 1))
    }

    static func raceDetail(_ row: RaceRowData) -> String {
        [row.distanceText, row.dateText].joined(separator: C.joiner)
    }
}
