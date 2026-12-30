import Foundation
import Insights

enum SameEffortChartBuilder {
    private typealias C = SameEffortViewConstants

    static func make(_ progress: SameEffortProgress) -> SameEffortChartData {
        let dots = progress.runs.compactMap { run in
            progress.pace(of: run).map { SameEffortDot(id: run.activityId, date: run.day.chartDate, value: $0) }
        }
        return SameEffortChartData(
            dots: dots, line: progress.trend.map { ChartPoint(date: $0.day.chartDate, value: $0.pace) },
            domain: domain(dots.map(\.value), padding: C.pacePadding), lowerIsUp: true
        )
    }

    static func make(_ endurance: LongRunEndurance) -> SameEffortChartData {
        let current = Set(endurance.recentRuns.map(\.activityId))
        let dots = endurance.runs.map {
            SameEffortDot(id: $0.activityId, date: $0.day.chartDate, value: $0.percent, isCurrent: current.contains($0.activityId))
        }
        return SameEffortChartData(
            dots: dots, limit: endurance.limit, domain: domain(dots.map(\.value) + [0, endurance.limit], padding: C.fadePadding), lowerIsUp: false
        )
    }

    private static func domain(_ values: [Double], padding: Double) -> ClosedRange<Double> {
        ((values.min() ?? 0) - padding)...((values.max() ?? 0) + padding)
    }
}
