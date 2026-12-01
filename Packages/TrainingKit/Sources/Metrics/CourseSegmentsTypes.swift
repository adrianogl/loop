public enum CourseKind: String, Codable, Sendable, CaseIterable {
    case loop
    case outAndBack
}

public enum CourseSegmentKind: String, Codable, Sendable, CaseIterable {
    case climb
    case flat
    case descent
}

public struct CourseSegment: Equatable, Sendable {
    public let startMeters: Double
    public let meters: Double
    public let grade: Double
    public let kind: CourseSegmentKind
    public let lap: Int

    public init(startMeters: Double, meters: Double, grade: Double, kind: CourseSegmentKind, lap: Int) {
        self.startMeters = startMeters
        self.meters = meters
        self.grade = grade
        self.kind = kind
        self.lap = lap
    }

    public var endMeters: Double { startMeters + meters }
}

public struct CoursePaceBand: Equatable, Sendable {
    public let low: Double
    public let high: Double

    public init(low: Double, high: Double) {
        self.low = low
        self.high = high
    }
}
