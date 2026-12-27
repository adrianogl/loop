import Foundation
import LoopCore
import Metrics
import SwiftUI

enum EvolutionForecastSeries {
    private typealias C = EvolutionForecastConstants

    static func line(_ points: [(Day, Double)], events: [PredictionEvent]) -> [ChartPoint] {
        let days = Set(events.map(\.day)).union([points.first?.0, points.last?.0].compactMap { $0 })
        return points.filter { days.contains($0.0) }.map { ChartPoint(date: $0.0.chartDate, value: $0.1) }
    }

    static func curve(_ points: [CGPoint]) -> Path {
        guard let first = points.first else { return Path() }
        let slopes = zip(points, points.dropFirst()).map { ($1.y - $0.y) / ($1.x - $0.x) }
        guard let start = slopes.first, let end = slopes.last else { return Path() }
        let inner = zip(slopes, slopes.dropFirst()).map { $0 * $1 <= 0 ? 0 : 2 * $0 * $1 / ($0 + $1) }
        let tangents = [start] + inner + [end]
        return Path { path in
            path.move(to: first)
            for index in slopes.indices {
                let (from, to) = (points[index], points[index + 1])
                let third = (to.x - from.x) / 3
                path.addCurve(
                    to: to,
                    control1: CGPoint(x: from.x + third, y: from.y + tangents[index] * third),
                    control2: CGPoint(x: to.x - third, y: to.y - tangents[index + 1] * third)
                )
            }
        }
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

    static func rule(_ value: Double, in domain: ClosedRange<Double>) -> EvolutionForecastRule {
        let span = domain.upperBound - domain.lowerBound
        return EvolutionForecastRule(
            value: value,
            isBelow: domain.upperBound - value > span * C.ruleLabelFraction
        )
    }

    static func nearest(_ events: [PredictionEvent], to date: Date) -> Int? {
        events.indices.min { abs(events[$0].day.chartDate.timeIntervalSince(date)) < abs(events[$1].day.chartDate.timeIntervalSince(date)) }
    }
}
