import LoopCore

public struct PredictionEvent: Codable, Sendable, Equatable {
    public var day: Day
    public var seconds: Double
    public var change: Double
    public var kind: EffortKind?
    public var kilometers: Double?

    public init(day: Day, seconds: Double, change: Double, kind: EffortKind?, kilometers: Double? = nil) {
        self.day = day
        self.seconds = seconds
        self.change = change
        self.kind = kind
        self.kilometers = kilometers
    }
}

public struct PredictionHistory: Sendable {
    public var points: [(Day, Double)]
    public var events: [PredictionEvent]

    public init(points: [(Day, Double)] = [], events: [PredictionEvent] = []) {
        self.points = points
        self.events = events
    }
}

struct PredictionStep {
    let day: Day
    let seconds: Double
    let best: [Effort]
}
