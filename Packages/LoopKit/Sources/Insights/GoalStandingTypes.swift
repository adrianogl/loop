import Foundation
import LoopCore

public enum GoalStandingProgress: Sendable, Equatable, Codable {
    case time(today: Double?, target: Double)
    case longRuns(met: Int, total: Int)
    case achieved(Day)
}

public struct GoalStandingRace: Sendable, Equatable, Codable {
    public let name: String
    public let day: Day

    public init(name: String, day: Day) {
        self.name = name
        self.day = day
    }
}

public struct GoalStanding: Sendable, Equatable, Codable, Identifiable {
    public let id: UUID
    public let distanceKm: Double
    public let targetSeconds: Double?
    public let race: GoalStandingRace?
    public let progress: GoalStandingProgress

    public init(id: UUID, distanceKm: Double, targetSeconds: Double?, race: GoalStandingRace?, progress: GoalStandingProgress) {
        self.id = id
        self.distanceKm = distanceKm
        self.targetSeconds = targetSeconds
        self.race = race
        self.progress = progress
    }
}
