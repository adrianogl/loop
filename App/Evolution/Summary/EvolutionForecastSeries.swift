import Foundation
import LoopCore
import Metrics
import SwiftUI

enum EvolutionForecastSeries {
    private typealias C = EvolutionForecastConstants

    static func line(_ points: [(Day, Double)], events: [PredictionEvent], raceDays: Set<Day> = []) -> [ChartPoint] {
        let days = raceDays.union(events.map(\.day)).union([points.first?.0, points.last?.0].compactMap { $0 })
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

    static func positions(_ data: EvolutionSparklineData, in size: CGSize) -> [CGPoint] {
        typealias B = EvolutionBlockConstants
        guard let domain = data.domain, let first = data.points.first?.date, let last = data.points.last?.date, last > first else { return [] }
        let duration = last.timeIntervalSince(first)
        let width = size.width - B.sparklineDot / 2
        let height = size.height - B.sparklineInset * 2
        return data.points.reduce(into: [CGPoint]()) { result, point in
            let ratio = (point.value - domain.lowerBound) / (domain.upperBound - domain.lowerBound)
            let position = CGPoint(
                x: width * point.date.timeIntervalSince(first) / duration,
                y: B.sparklineInset + height * (data.lowerIsBetter ? ratio : 1 - ratio)
            )
            if result.last?.x == position.x { result.removeLast() }
            result.append(position)
        }
    }

    static func scale(values lines: [Double], today: Double) -> EvolutionForecastScale {
        let values = lines + [today]
        let low = values.min() ?? today
        let high = values.max() ?? today
        let span = max(today * C.minimumSpanFraction, (high - low) * C.spanPadding)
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

    static func nearest(_ points: [ChartPoint], to date: Date) -> Int? {
        points.indices.min { abs(points[$0].date.timeIntervalSince(date)) < abs(points[$1].date.timeIntervalSince(date)) }
    }
}
