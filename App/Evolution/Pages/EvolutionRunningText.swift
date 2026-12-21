import Foundation
import Insights

enum EvolutionRunningText {
    typealias C = EvolutionRunningConstants

    static func sentence(kind: MetricKind, stats: MetricStats) -> String {
        let name = EvolutionConstants.metricNames[kind] ?? ""
        guard let change = EvolutionText.change(kind: kind, stats: stats), change.trend != .same else {
            return String(format: C.noChangeFormat, name)
        }
        return String(format: C.sentenceFormat, name, change.text)
    }

    static func predictionSentence(kind: MetricKind, card: MetricCardData, records: [PersonalRecord]) -> (primary: String, secondary: String?) {
        let label = EvolutionSummaryConstants.predictionLabels[kind] ?? ""
        let value = EvolutionText.value(card.stats.current, EvolutionConstants.metricFormats[kind])
        var extras: [String] = []
        if let meters = kind.predictionMeters, let seconds = card.stats.current,
           let comparison = EvolutionText.recordComparison(predicted: seconds, meters: meters, records: records) {
            extras.append(comparison.text.prefix(1).uppercased() + comparison.text.dropFirst() + ".")
        }
        if let garmin = card.garmin {
            extras.append(String(format: C.garminFormat, WorkoutListModel.clockText(garmin)))
        }
        return (String(format: C.predictionFormat, label, value), extras.isEmpty ? nil : extras.joined(separator: " "))
    }

    static func predictionValue(_ card: MetricCardData) -> String {
        let loop = EvolutionText.value(card.stats.current, .duration)
        guard let garmin = card.garmin else { return loop }
        return String(format: C.pairFormat, loop, WorkoutListModel.clockText(garmin))
    }
}
