public enum CourseLegRole: String, Codable, Sendable, Equatable {
    case lap
    case out
    case back
}

public struct CourseLeg: Sendable, Equatable {
    public let role: CourseLegRole
    public let from: Double
    public let to: Double
    public let startMeters: Double
    public let meters: Double

    public init(role: CourseLegRole, from: Double, to: Double, startMeters: Double, meters: Double) {
        self.role = role
        self.from = from
        self.to = to
        self.startMeters = startMeters
        self.meters = meters
    }

    public var endMeters: Double { startMeters + meters }
}

public struct CourseRoute: Sendable, Equatable {
    public let legs: [CourseLeg]
    public let finishGap: Double

    public init(legs: [CourseLeg], finishGap: Double) {
        self.legs = legs
        self.finishGap = finishGap
    }
}

public enum CourseRounding {}
