import LoopCore

public struct ZoneSeconds: Sendable, Equatable {
    public var day: Day
    public var seconds: [Double]

    public init(day: Day, seconds: [Double]) {
        self.day = day
        self.seconds = seconds
    }
}

public struct ZoneShift: Sendable, Equatable, Codable {
    public var now: [Double]
    public var before: [Double]?

    public init(now: [Double], before: [Double]?) {
        self.now = now
        self.before = before
    }
}
