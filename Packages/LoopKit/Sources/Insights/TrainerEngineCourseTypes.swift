import Metrics

public struct TrainerStepCourse: Codable, Sendable, Equatable {
    public var kind: CourseSegmentKind
    public var grade: Double
    public var lap: Int
    public var paceShift: Double?
    public var role: CourseLegRole?

    public init(kind: CourseSegmentKind, grade: Double, lap: Int, paceShift: Double? = nil, role: CourseLegRole? = nil) {
        self.kind = kind
        self.grade = grade
        self.lap = lap
        self.paceShift = paceShift
        self.role = role == .lap ? nil : role
    }
}

public enum CourseChoice: Codable, Sendable, Equatable, Hashable {
    case course(String)
    case none

    private enum CodingKeys: String, CodingKey {
        case course
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self = try container.decodeIfPresent(String.self, forKey: .course).map(CourseChoice.course) ?? .none
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if case .course(let id) = self { try container.encode(id, forKey: .course) }
    }

    public var courseId: String? {
        if case .course(let id) = self { return id }
        return nil
    }
}

public struct CourseHillNeed: Sendable, Equatable {
    public let hillMeters: Double
    public let approachMeters: Double
    public let repeats: Int

    public init(hillMeters: Double, approachMeters: Double, repeats: Int) {
        self.hillMeters = hillMeters
        self.approachMeters = approachMeters
        self.repeats = repeats
    }
}
