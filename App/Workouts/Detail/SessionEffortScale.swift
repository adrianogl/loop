import WorkoutAnalysis

enum SessionEffortScale {
    private typealias C = SessionEffortConstants

    static func domain(_ chart: SessionEffortChart, metric: EffortMetric) -> ClosedRange<Double> {
        switch metric {
        case .pace:
            let values = chart.pace.flatMap { $0.map(\.value) } + chart.paceBands.flatMap { [$0.low, $0.high ?? $0.low] }
            return padded(values.map { -$0 }, minimum: C.minimumPaceSpan)
        case .heartRate:
            let series = chart.heartRate.filter { $0.x >= chart.end * C.rampShare }.map(\.value)
            let bands = chart.heartRateBands.flatMap { [$0.low, $0.high ?? $0.low] }
            return padded(series + bands, minimum: C.minimumHeartRateSpan)
        }
    }

    static func position(_ value: Double, metric: EffortMetric, in domain: ClosedRange<Double>) -> Double {
        let position = metric == .pace ? -value : value
        return min(max(position, domain.lowerBound), domain.upperBound)
    }

    static func range(_ band: SessionEffortBand, metric: EffortMetric, in domain: ClosedRange<Double>) -> ClosedRange<Double> {
        let edges = [
            position(band.low, metric: metric, in: domain),
            band.high.map { position($0, metric: metric, in: domain) } ?? domain.upperBound,
        ].sorted()
        return edges[0] ... edges[1]
    }

    private static func padded(_ values: [Double], minimum: Double) -> ClosedRange<Double> {
        guard let low = values.min(), let high = values.max() else { return 0 ... 1 }
        let span = max(high - low, minimum)
        let middle = (low + high) / 2
        let half = span * (0.5 + C.domainPadding)
        return middle - half ... middle + half
    }
}
