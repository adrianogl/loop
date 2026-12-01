public struct RoutePoint: Equatable, Sendable {
    public let lat: Double
    public let lon: Double
    public let altitude: Double?

    public init(lat: Double, lon: Double, altitude: Double? = nil) {
        self.lat = lat
        self.lon = lon
        self.altitude = altitude
    }
}

public struct RouteSpan: Equatable, Sendable {
    public let start: Int
    public let end: Int
    public let meters: Double

    public init(start: Int, end: Int, meters: Double) {
        self.start = start
        self.end = end
        self.meters = meters
    }
}

public struct LapDetection: Equatable, Sendable {
    public let approach: RouteSpan?
    public let laps: [RouteSpan]
    public let repeated: Bool
    public let similar: Bool

    public init(approach: RouteSpan?, laps: [RouteSpan], repeated: Bool, similar: Bool) {
        self.approach = approach
        self.laps = laps
        self.repeated = repeated
        self.similar = similar
    }
}
