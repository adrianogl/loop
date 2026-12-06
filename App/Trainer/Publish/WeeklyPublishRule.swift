import Foundation
import Insights
import TrainingCore

enum WeeklyPublishRule {
    private typealias C = WeeklyPublishConstants

    static func decide(
        today: Day, hour: Int, published: Day?, longDone: (Day) -> Bool, longPostponed: (Day) -> Bool = { _ in false }
    ) -> WeeklyPublishDecision? {
        let current = today.weekStart
        for closed in [current, current.adding(days: -C.daysPerWeek)] {
            if let decision = weekly(closed: closed, today: today, hour: hour, published: published, longDone: longDone, longPostponed: longPostponed) {
                return decision
            }
        }
        guard published == nil else { return nil }
        return WeeklyPublishDecision(closedStart: current.adding(days: -C.daysPerWeek), nextStart: current, trigger: .time)
    }

    private static func weekly(
        closed: Day, today: Day, hour: Int, published: Day?, longDone: (Day) -> Bool, longPostponed: (Day) -> Bool
    ) -> WeeklyPublishDecision? {
        let next = closed.adding(days: C.daysPerWeek)
        if let published, published.mainISOWeekStart >= next.mainISOWeekStart { return nil }
        let saturday = closed.firstDay(onISOWeekday: C.saturdayISOWeekday)
        let longDay = longPostponed(closed) ? saturday.adding(days: 1) : saturday
        let catchUp = max(next, longDay.adding(days: 1))
        guard longDay <= today, today <= catchUp else { return nil }
        if longDone(longDay) {
            return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long)
        }
        guard today != longDay || today == catchUp || hour >= C.publishHour else { return nil }
        return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time)
    }

    static func longDone(planned: TrainerDayKind?, hasRunPlan: Bool, runMeters: [Double]) -> Bool {
        guard runMeters.contains(where: { $0 > 0 }) else { return false }
        return hasRunPlan ? planned == .long : true
    }
}
