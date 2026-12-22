import Foundation
import Insights
import LoopCore

struct SidebarWeekSummary: Equatable {
    let doneMeters: Double
    let plannedMeters: Double
    let doneWorkouts: Int
    let plannedWorkouts: Int
    let bars: [DSWeekBar]
    let next: String?
}

struct SidebarRace: Equatable, Sendable {
    let name: String
    let day: Day
    let meters: Double
    let goal: GoalStanding?
}

struct SidebarGoals: Equatable, Sendable {
    let race: SidebarRace?
    let others: [GoalStanding]
}

struct SidebarGoalsToken: Equatable {
    let data: SyncDataToken
    let edits: [Date]
}
