import WorkoutAnalysis

struct WorkoutBarScale {
    let metric: WorkoutBarMetric
    private let bottom: Double
    private let top: Double

    private typealias C = WorkoutBarConstants

    init(_ bars: [WorkoutBar], metric: WorkoutBarMetric) {
        self.metric = metric
        let values = bars.filter { !$0.isPause }.compactMap { Self.level($0, metric: metric) }
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let padding = max((high - low) * C.scalePaddingRatio, metric == .pace ? C.minimumPacePadding : C.minimumHeartRatePadding)
        bottom = low - padding
        top = high + (high - bottom) * C.topPaddingRatio
    }

    func share(_ bar: WorkoutBar) -> Double {
        guard !bar.isPause, let level = Self.level(bar, metric: metric), top > bottom else { return C.pauseShare }
        return min(1, max(C.pauseShare, (level - bottom) / (top - bottom)))
    }

    static func weight(_ bar: WorkoutBar) -> Double {
        guard !bar.isPause else { return C.pauseWeight }
        let meters = max(bar.block.distance, C.shortestMeters)
        return min(C.largestWeight, C.shortestWeight * (meters / C.shortestMeters).squareRoot())
    }

    private static func level(_ bar: WorkoutBar, metric: WorkoutBarMetric) -> Double? {
        switch metric {
        case .pace: bar.block.avgSpeed.flatMap { $0 > 0 ? -WorkoutConstants.metersPerKilometer / $0 : nil }
        case .heartRate: bar.block.avgHeartRate.map(Double.init)
        }
    }
}
