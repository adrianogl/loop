import LoopCore

public struct GarminPredictionSeries: Sendable {
    public var points: [(Day, Double)]
    public var lastYear: [(Day, Double)]

    public init(points: [(Day, Double)], lastYear: [(Day, Double)]) {
        self.points = points
        self.lastYear = lastYear
    }

    public var isEmpty: Bool { points.isEmpty && lastYear.isEmpty }
}
