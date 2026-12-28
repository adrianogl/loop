import Foundation
import Insights
import LoopCore

struct TargetRaceSummary: Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let day: Day
    let meters: Double
    let predictionSeconds: Double?
    let goal: GoalStanding?
}

struct RaceGoals: Codable, Equatable, Sendable {
    let race: TargetRaceSummary?
    let others: [GoalStanding]
}

struct RaceGoalsToken: Equatable {
    let day: Day
    let data: SyncDataToken
    let edits: [Date]
}
