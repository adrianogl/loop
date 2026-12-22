import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum GoalStandingText {
    private typealias C = GoalStandingConstants

    static func title(_ standing: GoalStanding) -> String {
        let kilometers = GoalsText.kilometers(standing.distanceKm)
        guard let target = standing.targetSeconds else { return String(format: C.longTitleFormat, kilometers) }
        return String(format: C.titleFormat, kilometers, WorkoutFormat.clock(target))
    }

    static func status(_ standing: GoalStanding) -> String? {
        switch standing.progress {
        case .time(let today, let target):
            guard let today else { return nil }
            let gap = (today - target).rounded()
            if gap > 0 { return String(format: C.remainingFormat, GoalBulletLayout.duration(gap)) }
            return DSStateTone.good.marked(gap == 0 ? C.reached : String(format: C.aheadFormat, GoalBulletLayout.duration(-gap)))
        case .longRuns(let met, let total):
            return total > 0 ? String(format: C.longRunsFormat, met, total) : nil
        case .achieved(let day):
            return DSStateTone.good.marked(String(format: C.achievedFormat, GoalsChatFacts.shortDay(day)))
        }
    }

    static func today(_ standing: GoalStanding) -> String? {
        guard case .time(let today, _) = standing.progress else { return nil }
        return today.map { String(format: C.todayFormat, WorkoutFormat.clock($0)) } ?? C.noPrediction
    }

    static func countdown(_ standing: GoalStanding, today: Day) -> String? {
        guard let race = standing.race else { return nil }
        switch today.days(until: race.day) {
        case 0: return C.raceToday
        case 1: return C.raceTomorrow
        case let days: return String(format: C.raceDaysFormat, days)
        }
    }
}
