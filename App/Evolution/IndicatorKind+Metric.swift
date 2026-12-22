import Insights

extension IndicatorKind {
    var metric: MetricKind {
        switch self {
        case .racePrediction: .prediction10k
        case .vo2max: .vo2max
        case .fitness: .fitness
        case .zone2Pace: .zone2Pace
        case .thresholdPace: .thresholdPace
        case .monthlyVolume: .monthlyVolume
        }
    }
}
