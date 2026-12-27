import Foundation
import LoopCore
import Metrics

enum EvolutionForecastSeries {
    private typealias C = EvolutionForecastConstants

    static func steps(_ points: [(Day, Double)]) -> [ChartPoint] {
        var steps: [(Day, Double)] = []
        for point in points where steps.last.map({ $0.1.rounded() != point.1.rounded() }) ?? true { steps.append(point) }
        if let last = points.last, let kept = steps.last, kept.0 != last.0 { steps.append(last) }
        return steps.map { ChartPoint(date: $0.0.chartDate, value: $0.1) }
    }

    static func scale(_ distance: EvolutionDistance, includesRules: Bool) -> EvolutionForecastScale {
        let rules = includesRules ? [distance.target, distance.record].compactMap { $0 } : []
        let values = distance.points.map(\.value) + [distance.today] + rules
        let low = values.min() ?? distance.today
        let high = values.max() ?? distance.today
        let span = max(distance.today * C.minimumSpanFraction, (high - low) * C.spanPadding)
        let center = (low + high) / 2
        let domain = (center - span / 2)...(center + span / 2)
        let step = C.axisSteps.first { span / $0 <= C.axisIntervals } ?? C.fallbackAxisStep
        return EvolutionForecastScale(
            domain: domain, marks: Array(stride(from: (domain.lowerBound / step).rounded(.up) * step, through: domain.upperBound, by: step))
        )
    }

    static func rule(_ value: Double, avoiding other: Double?, in domain: ClosedRange<Double>) -> EvolutionForecastRule {
        let span = domain.upperBound - domain.lowerBound
        return EvolutionForecastRule(
            value: value,
            isTrailing: other.map { abs($0 - value) < span * C.ruleLabelFraction } ?? false,
            isBelow: domain.upperBound - value > span * C.ruleLabelFraction
        )
    }

    static func nearest(_ events: [PredictionEvent], to date: Date) -> Int? {
        events.indices.min { abs(events[$0].day.chartDate.timeIntervalSince(date)) < abs(events[$1].day.chartDate.timeIntervalSince(date)) }
    }
}
