import Foundation
import LoopCore

public enum PlanBadgeKind: String, Codable, Sendable {
    case long
    case threshold
    case vo2max
    case strength
    case lightWeek
    case goal
    case record
    case planStreak
    case weekScore
    case planDone
    case totalDistance
    case runCount
    case longRun
    case totalAscent
    case strengthCount
    case runWeeks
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

    public init(done: Int, total: Int, nextDay: Day?) {
        self.done = done
        self.total = total
        self.nextDay = nextDay
    }

    public var share: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }
}

public struct PlanBadge: Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: PlanBadgeKind
    public let title: String
    public let earned: PlanBadgeEarned?
    public let progress: PlanBadgeProgress?
    public let isOpen: Bool
    public let dueDay: Day?
    public let bestScore: Int?

    public init(id: String, kind: PlanBadgeKind, title: String, earned: PlanBadgeEarned?, progress: PlanBadgeProgress?, isOpen: Bool, dueDay: Day? = nil, bestScore: Int? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.earned = earned
        self.progress = progress
        self.isOpen = isOpen
        self.dueDay = dueDay
        self.bestScore = bestScore
    }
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

    public init(block: String, name: String, badges: [PlanBadge], next: PlanBadge?) {
        self.block = block
        self.name = name
        self.badges = badges
        self.next = next
    }

    public var earnedCount: Int { earned.count }

    public var earned: [PlanBadge] {
        badges.filter { $0.earned != nil }.enumerated()
            .sorted { lhs, rhs in
                guard let left = lhs.element.earned?.day, let right = rhs.element.earned?.day, left != right else { return lhs.offset < rhs.offset }
                return left < right
            }
            .map(\.element)
    }

    public var open: [PlanBadge] {
        let others = badges.filter { $0.earned == nil && $0.isOpen && $0.id != next?.id }.enumerated()
            .sorted { lhs, rhs in
                let left = lhs.element.progress?.share ?? 0
                let right = rhs.element.progress?.share ?? 0
                return left == right ? lhs.offset < rhs.offset : left > right
            }
            .map(\.element)
        return [next].compactMap { $0 } + others
    }

    public var closed: [PlanBadge] { badges.filter { $0.earned == nil && !$0.isOpen } }
}
