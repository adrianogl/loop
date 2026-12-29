public enum CourseTerrain: String, Codable, Sendable {
    case climb, flat, descent
}

public enum CourseTargetLeg: String, Codable, Sendable {
    case out, back

    public var fact: Double {
        switch self {
        case .out: 1
        case .back: 2
        }
    }
}

public struct CourseTarget: Codable, Sendable, Equatable {
    public var startMeters: Double
    public var meters: Double
    public var terrain: CourseTerrain
    public var grade: Double
    public var lap: Int
    public var paceShift: Double
    public var leg: CourseTargetLeg?

    public init(
        startMeters: Double, meters: Double, terrain: CourseTerrain, grade: Double, lap: Int, paceShift: Double, leg: CourseTargetLeg? = nil
    ) {
        self.startMeters = startMeters
        self.meters = meters
        self.terrain = terrain
        self.grade = grade
        self.lap = lap
        self.paceShift = paceShift
        self.leg = leg
    }

    public var endMeters: Double { startMeters + meters }
}

public struct CourseAdjustment: Codable, Sendable, Equatable {
    public var targets: [CourseTarget]

    public init(targets: [CourseTarget]) {
        self.targets = targets
    }
}

public struct CourseReviewRow: Sendable, Equatable {
    public let position: Int
    public let target: CourseTarget
    public let fastest: Double?
    public let slowest: Double?
    public let pace: Double?
    public let status: BlockStatus

    public init(position: Int, target: CourseTarget, fastest: Double?, slowest: Double?, pace: Double?, status: BlockStatus) {
        self.position = position
        self.target = target
        self.fastest = fastest
        self.slowest = slowest
        self.pace = pace
        self.status = status
    }

    public var flatFastest: Double? { fastest.map { $0 - target.paceShift } }
    public var flatSlowest: Double? { slowest.map { $0 - target.paceShift } }
}

public struct CourseReview: Sendable, Equatable {
    public let rows: [CourseReviewRow]
    public let inTarget: Int
    public let total: Int
    public let highlight: CourseReviewRow?

    public init(rows: [CourseReviewRow], inTarget: Int, total: Int, highlight: CourseReviewRow?) {
        self.rows = rows
        self.inTarget = inTarget
        self.total = total
        self.highlight = highlight
    }
}
