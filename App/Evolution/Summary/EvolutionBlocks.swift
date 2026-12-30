import Foundation
import Insights

enum EvolutionBlocks {
    private typealias C = EvolutionBlockConstants
    private typealias T = EvolutionForecastText

    static func forecast(_ distances: [EvolutionDistance]) -> [EvolutionBlockData] {
        distances.map { distance in
            EvolutionBlockData(
                label: distance.label,
                isRace: distance.isRace,
                caption: distance.isRace ? distance.reference.caption : nil,
                value: WorkoutListModel.clockText(distance.today),
                change: EvolutionSummaryText.predictionChange(distance.change, today: distance.today).map { EvolutionBlockChange(text: $0.text, trend: $0.trend) },
                target: distance.isRace ? distance.reference.target.map { target(today: distance.today, target: $0) } : nil,
                notes: distance.isRace ? [] : notes(distance),
                sparkline: EvolutionSparklineData(
                    points: distance.points,
                    domain: EvolutionForecastSeries.scale(values: distance.points.map(\.value), today: distance.today).domain,
                    lowerIsBetter: true
                ),
                route: EvolutionDistances.route(meters: distance.meters)
            )
        }
    }

    static func indicators(_ indicators: [IndicatorDumbbellData], cards: [MetricKind: MetricCardData], sameEffort: SameEffortReport = .empty) -> [EvolutionBlockData] {
        gridIndicators(sameEffort).compactMap { kind in indicators.first { $0.kind == kind && $0.today != nil } }.map { indicator in
            let points = cards[indicator.kind.metric]?.chart.average ?? []
            return EvolutionBlockData(
                label: indicator.name,
                value: indicator.todayText,
                change: indicator.changeText.flatMap { text in
                    indicator.trend.shown.map { EvolutionBlockChange(text: text, trend: text == EvolutionForecastConstants.stable ? .same : $0) }
                },
                sparkline: EvolutionSparklineData(points: points, domain: domain(points.map(\.value)), lowerIsBetter: indicator.lowerIsBetter),
                route: .metric(indicator.kind.metric)
            )
        }
    }

    static func gridIndicators(_ report: SameEffortReport) -> [IndicatorKind] {
        let shown = sameEffortIndicators(report)
        return EvolutionSummaryConstants.sameEffortIndicators.filter { !shown.contains($0.indicator) }.map(\.indicator) + EvolutionSummaryConstants.gridIndicators
    }

    static func sameEffortIndicators(_ report: SameEffortReport) -> Set<IndicatorKind> {
        Set(EvolutionSummaryConstants.sameEffortIndicators.filter { report[$0.effort] != nil }.map(\.indicator))
    }

    static func rows(_ blocks: [EvolutionBlockData], columns: Int) -> [[EvolutionBlockData]] {
        let others = blocks.filter { !$0.isRace }
        return blocks.filter(\.isRace).map { [$0] } + stride(from: 0, to: others.count, by: columns).map { Array(others[$0..<min($0 + columns, others.count)]) }
    }

    static func spoken(_ block: EvolutionBlockData) -> String {
        let change = block.change.map { change in
            change.trend == .same ? change.text : "\(DSDelta.word(change.trend).lowercased())\(C.spokenSeparator)\(change.text)"
        }
        let target = block.target.map { String(format: C.targetFormat, $0.time) + C.spokenSeparator + $0.remaining }
        return ([block.label, block.caption, block.value, change, target] + block.notes.map(\.text)).compactMap { $0 }.joined(separator: C.spokenSeparator)
    }

    private static func target(today: Double, target: Double) -> EvolutionBlockTarget {
        EvolutionBlockTarget(time: WorkoutListModel.clockText(target), remaining: EvolutionSummaryText.remaining(today: today, target: target))
    }

    private static func notes(_ distance: EvolutionDistance) -> [EvolutionBlockNote] {
        let record = T.record(today: distance.today, record: distance.reference.record)
        return [EvolutionBlockNote(text: record.text, isRecord: record.beats)]
            + [distance.reference.target.map { EvolutionBlockNote(text: T.goal(today: distance.today, target: $0), isRecord: false) }].compactMap { $0 }
    }

    private static func domain(_ values: [Double]) -> ClosedRange<Double>? {
        guard let low = values.min(), let high = values.max() else { return nil }
        return low < high ? low...high : (low - 1)...(high + 1)
    }
}
