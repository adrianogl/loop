import Foundation
import Insights
import TrainingCore

enum WeeklyPublishRule {
    private typealias C = WeeklyPublishConstants

    static func decide(
        today: Day, hour: Int, published: Day?, longDone: (Day) -> Bool, longPostponed: (Day) -> Bool = { _ in false }
    ) -> WeeklyPublishDecision? {
        if let decision = weekly(today: today, hour: hour, published: published, longDone: longDone, longPostponed: longPostponed) { return decision }
        guard published == nil else { return nil }
        return WeeklyPublishDecision(closedStart: today.weekStart.adding(days: -C.daysPerWeek), nextStart: today.weekStart, trigger: .time)
    }

    private static func weekly(today: Day, hour: Int, published: Day?, longDone: (Day) -> Bool, longPostponed: (Day) -> Bool) -> WeeklyPublishDecision? {
        let offset = today.weekStart.days(until: today)
        let closed: Day
        switch offset {
        case C.saturdayOffset, C.sundayOffset: closed = today.weekStart
        case C.mondayOffset: closed = today.weekStart.adding(days: -C.daysPerWeek)
        default: return nil
        }
        let next = closed.adding(days: C.daysPerWeek)
        if let published, published >= next { return nil }
        let longOffset = longPostponed(closed) ? C.sundayOffset : C.saturdayOffset
        guard offset == C.mondayOffset || offset >= longOffset else { return nil }
        if longDone(closed.adding(days: longOffset)) {
            return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long)
        }
        guard offset != longOffset || hour >= C.publishHour else { return nil }
        return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time)
    }

    static func longDone(planned: TrainerDayKind?, hasRunPlan: Bool, runMeters: [Double]) -> Bool {
        guard runMeters.contains(where: { $0 > 0 }) else { return false }
        return hasRunPlan ? planned == .long : true
    }
}
