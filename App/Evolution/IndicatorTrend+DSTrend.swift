import Insights

extension IndicatorTrend {
    var shown: DSTrend? {
        self == .unknown ? nil : ds
    }

    var ds: DSTrend {
        switch self {
        case .better: .better
        case .worse: .worse
        case .same, .unknown: .same
        }
    }
}
