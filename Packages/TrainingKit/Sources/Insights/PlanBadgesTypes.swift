import Foundation
import TrainingCore

public enum PlanBadgeKind: String, Codable, Sendable {
    case long
    case threshold
    case vo2max
    case strength
    case lightWeek
    case goal
    case record
}

public struct PlanBadgeEarned: Codable, Sendable, Equatable {
    public let id: String
    public let block: String
    public let kind: PlanBadgeKind
    public let title: String
    public let day: Day
    public let activityId: Int64?

    public init(id: String, block: String, kind: PlanBadgeKind, title: String, day: Day, activityId: Int64?) {
        self.id = id
        self.block = block
        self.kind = kind
        self.title = title
        self.day = day
        self.activityId = activityId
    }
}

public struct PlanBadgeProgress: Sendable, Equatable {
    public let done: Int
    public let total: Int
    public let nextDay: Day?

    public var share: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }
}

public struct PlanBadge: Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: PlanBadgeKind
    public let title: String
    public let earned: PlanBadgeEarned?
    public let progress: PlanBadgeProgress?
    public let isOpen: Bool
}

public struct PlanBadgeRecord: Sendable, Equatable {
    public let meters: Double
    public let seconds: Double
    public let activityId: Int64
    public let day: Day
    public let improved: Bool

    public init(meters: Double, seconds: Double, activityId: Int64, day: Day, improved: Bool) {
        self.meters = meters
        self.seconds = seconds
        self.activityId = activityId
        self.day = day
        self.improved = improved
    }
}

public struct PlanBadgeBoard: Sendable, Equatable {
    public let block: String
    public let name: String
    public let badges: [PlanBadge]
    public let next: PlanBadge?

    public var earnedCount: Int { badges.filter { $0.earned != nil }.count }
}
