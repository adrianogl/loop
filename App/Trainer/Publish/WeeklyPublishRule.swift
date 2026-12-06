import Foundation
import Insights
import TrainingCore

enum WeeklyPublishRule {
    private typealias C = WeeklyPublishConstants

    static func decide(
        today: Day, hour: Int, minute: Int = 0, published: Day?, longDone: (Day) -> Bool,
        long: (Day) -> WeeklyPublishLong = { Self.long(plan: nil, closed: $0) }, publishMinutes: Int = C.defaultPublishMinutes
    ) -> WeeklyPublishDecision? {
        let current = today.weekStart
        let clock = hour * C.minutesPerHour + minute
        for closed in [current, current.adding(days: -C.daysPerWeek)] {
            let anchor = anchor(closed: closed, long: long(closed))
            if let decision = weekly(closed: closed, anchor: anchor, today: today, clock: clock, publishMinutes: publishMinutes, published: published, longDone: longDone) {
                return decision
            }
        }
        guard published == nil else { return nil }
        return WeeklyPublishDecision(closedStart: current.adding(days: -C.daysPerWeek), nextStart: current, trigger: .time)
    }

    static func long(plan: TrainerPlan?, closed: Day) -> WeeklyPublishLong {
        guard let plan else { return WeeklyPublishLong(day: closed.firstDay(onISOWeekday: C.saturdayISOWeekday), postponed: false) }
        let week = closed.mainISOWeekStart
        if let postpone = TrainerEngine.longPostpone(plan, week: week) { return WeeklyPublishLong(day: postpone.to, postponed: true) }
        if let workout = plan.workouts.first(where: { $0.kind == .long && $0.day.isoWeekStart == week }) {
            return WeeklyPublishLong(day: workout.day, postponed: false)
        }
        return WeeklyPublishLong(day: closed.firstDay(onISOWeekday: plan.dayPreference.longDay), postponed: false)
    }

    static func anchor(closed: Day, long: WeeklyPublishLong) -> WeeklyPublishAnchor {
        let offset = closed.days(until: long.day)
        let lastOffset = long.postponed ? C.daysPerWeek : C.lastDayOffset
        guard (C.firstLongAnchorOffset...lastOffset).contains(offset) else {
            return WeeklyPublishAnchor(day: closed.adding(days: C.lastDayOffset), isLong: false, postponed: false)
        }
        return WeeklyPublishAnchor(day: long.day, isLong: true, postponed: long.postponed)
    }

    private static func weekly(
        closed: Day, anchor: WeeklyPublishAnchor, today: Day, clock: Int, publishMinutes: Int, published: Day?, longDone: (Day) -> Bool
    ) -> WeeklyPublishDecision? {
        let next = closed.adding(days: C.daysPerWeek)
        if let published, published.mainISOWeekStart >= next.mainISOWeekStart { return nil }
        let longDay = anchor.day
        let catchUp = max(next, longDay.adding(days: 1))
        guard longDay <= today, today <= catchUp else { return nil }
        if anchor.isLong, longDone(longDay) {
            return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long)
        }
        guard today != longDay || today == catchUp || clock >= publishMinutes else { return nil }
        return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time)
    }

    static func longDone(planned: TrainerDayKind?, hasRunPlan: Bool, runMeters: [Double]) -> Bool {
        guard runMeters.contains(where: { $0 > 0 }) else { return false }
        return hasRunPlan ? planned == .long : true
    }
}
