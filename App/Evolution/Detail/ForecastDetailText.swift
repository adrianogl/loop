import Foundation
import Insights

enum ForecastDetailText {
    typealias C = ForecastDetailConstants

    static func sentence(today: Double?, change: Double?, period: MetricPeriod) -> (primary: String, secondary: String?) {
        guard let today else { return (MetricDetailConstants.noDataPrimary, C.missingSentence) }
        guard let change, let phrase = EvolutionSummaryText.predictionChange(change, today: today) else { return (C.noComparison, nil) }
        let previous = String(
            format: C.previousFormat, MetricDetailText.capitalized(EvolutionConstants.verdictReferences[period] ?? ""), WorkoutListModel.clockText(today - change)
        )
        return (String(format: C.sentenceFormat, MetricDetailText.capitalized(phrase.text)), previous)
    }

    static func lanes(today: Double, change: Double?, reference: ForecastReference, tracksRecord: Bool) -> [ForecastLane] {
        [
            ForecastLane(title: C.today, value: WorkoutListModel.clockText(today), style: .number),
            EvolutionSummaryText.predictionChange(change, today: today).map { ForecastLane(title: C.change, value: $0.text, style: .phrase) },
            targetLane(today: today, target: reference.target),
            recordLane(today: today, record: reference.record, tracksRecord: tracksRecord),
        ].compactMap { $0 }
    }

    private static func targetLane(today: Double, target: Double?) -> ForecastLane {
        guard let target else { return ForecastLane(title: C.target, value: C.missingTarget, style: .missing) }
        return ForecastLane(
            title: String(format: C.targetFormat, WorkoutListModel.clockText(target)), value: EvolutionSummaryText.remaining(today: today, target: target), style: .phrase
        )
    }

    private static func recordLane(today: Double, record: Double?, tracksRecord: Bool) -> ForecastLane? {
        guard let record else { return tracksRecord ? ForecastLane(title: C.record, value: C.missingRecord, style: .missing) : nil }
        let title = String(format: C.recordFormat, WorkoutListModel.clockText(record))
        let gap = (record - today).rounded()
        guard gap != 0 else { return ForecastLane(title: title, value: C.recordEqual, style: .phrase) }
        return ForecastLane(
            title: title, value: String(format: gap > 0 ? C.recordBelowFormat : C.recordAboveFormat, EvolutionForecastText.duration(gap)), style: gap > 0 ? .record : .phrase
        )
    }
}
