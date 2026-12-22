public enum WorkoutStopReason: String, Sendable, Equatable, Codable {
    case plannedRest, crossing, habitual, unknown
}

public struct WorkoutStop: Sendable, Equatable, Identifiable {
    public var number: Int
    public var startMeters: Double
    public var startSeconds: Double?
    public var seconds: Double
    public var latitude: Double?
    public var longitude: Double?
    public var reason: WorkoutStopReason

    public init(
        number: Int, startMeters: Double, startSeconds: Double? = nil, seconds: Double,
        latitude: Double? = nil, longitude: Double? = nil, reason: WorkoutStopReason
    ) {
        self.number = number
        self.startMeters = startMeters
        self.startSeconds = startSeconds
        self.seconds = seconds
        self.latitude = latitude
        self.longitude = longitude
        self.reason = reason
    }

    public var id: Int { number }
}

public struct WorkoutStopPin: Sendable, Equatable, Identifiable {
    public var numbers: [Int]
    public var latitude: Double
    public var longitude: Double
    public var reason: WorkoutStopReason

    public init(numbers: [Int], latitude: Double, longitude: Double, reason: WorkoutStopReason) {
        self.numbers = numbers
        self.latitude = latitude
        self.longitude = longitude
        self.reason = reason
    }

    public var id: Int { numbers.first ?? 0 }
}
