import Foundation
import Insights
import LoopCore

struct GamificationSnapshot: Equatable {
    let today: Day
    let isActive: Bool
    let streak: PlanStreakSummary
    let weeks: [PlanWeekResult]
    let ledger: [PlanStreakWeek]
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?
    let challengeWeeks: [PhaseChallengeWeek]

    var currentWeek: PlanWeekResult? { weeks.first { !$0.isClosed } }

    func week(displayedFrom start: Day) -> PlanWeekResult? {
        weeks.first { $0.start == start.mainISOWeekStart }
    }
}

enum AchievementsTab: Hashable, Sendable {
    case plan
    case history
}

struct WeekScoreDisplay: Equatable {
    let score: PlanWeekScore
    let headline: String
    let bars: [PlanScoreBar]
    let isAboveExpected: Bool
}

struct GamificationInput: Sendable {
    let plan: TrainerPlan
    let isActive: Bool
    let history: TrainerHistory
    let strength: PlanStrengthSchedule
    let heartRateCeiling: Int?
    let heartRateCeilings: [Day: Int]
    let today: Day
}
