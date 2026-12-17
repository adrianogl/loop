import Foundation

enum PredictionSeries: String, CaseIterable, Sendable {
    case loop
    case garmin
    case loopLastYear
    case garminLastYear
    case races

    var isLine: Bool { self != .races }
}

struct PredictionSeriesSelection: Equatable, Sendable {
    var shown: Set<PredictionSeries>
}

enum PredictionSeriesMark {
    case line(dashed: Bool, width: CGFloat)
    case bar
}
