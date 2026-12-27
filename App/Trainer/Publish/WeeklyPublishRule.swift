import Foundation
import Insights
import LoopCore

enum WeeklyPublishRule {
    private typealias C = WeeklyPublishConstants

    static func decide(
        today: Day, hour: Int, minute: Int = 0, published: Day?, runDone: (Day) -> Bool,
        lastRun: (Day) -> WeeklyPublishLastRun = { Self.lastRun(plan: nil, closed: $0) },
        publishMinutes: Int = C.defaultPublishMinutes, endedByHand: (Day) -> Bool = { _ in false }
    ) -> WeeklyPublishDecision? {
        let current = today.weekStart
        let clock = hour * C.minutesPerHour + minute
        for closed in [current, current.adding(days: -C.daysPerWeek)] {
            if endedByHand(closed), !isPublished(closed, published: published) {
                return WeeklyPublishDecision(closedStart: closed, nextStart: closed.adding(days: C.daysPerWeek), trigger: .manual)
            }
            let anchor = anchor(closed: closed, lastRun: lastRun(closed))
            if let decision = weekly(closed: closed, anchor: anchor, today: today, clock: clock, publishMinutes: publishMinutes, published: published, runDone: runDone) {
                return decision
            }
        }
        guard published == nil else { return nil }
        return WeeklyPublishDecision(closedStart: current.adding(days: -C.daysPerWeek), nextStart: current, trigger: .time)
    }

    static func lastRun(plan: TrainerPlan?, closed: Day) -> WeeklyPublishLastRun {
        guard let plan else {
            return WeeklyPublishLastRun(day: closed.firstDay(onISOWeekday: C.saturdayISOWeekday), isLong: true, postponed: false)
        }
        let postponedTo = TrainerEngine.longPostpone(plan, week: closed.mainISOWeekStart)?.to
        let end = max(closed.adding(days: C.lastDayOffset), postponedTo ?? closed)
        let runs = plan.workouts.filter { $0.kind != .off && closed <= $0.day && $0.day <= end }
        guard let last = runs.max(by: { $0.day < $1.day }) else {
            return WeeklyPublishLastRun(day: closed.firstDay(onISOWeekday: plan.dayPreference.longDay), isLong: true, postponed: false)
        }
        return WeeklyPublishLastRun(day: last.day, isLong: last.kind == .long, postponed: last.day == postponedTo)
    }

    static func anchor(closed: Day, lastRun: WeeklyPublishLastRun) -> WeeklyPublishAnchor {
        let offset = closed.days(until: lastRun.day)
        let lastOffset = lastRun.postponed ? C.daysPerWeek : C.lastDayOffset
        guard (C.firstRunAnchorOffset...lastOffset).contains(offset) else {
            return WeeklyPublishAnchor(day: closed.adding(days: C.lastDayOffset), isRun: false, isLong: false, postponed: false)
        }
        return WeeklyPublishAnchor(day: lastRun.day, isRun: true, isLong: lastRun.isLong, postponed: lastRun.postponed)
    }

    private static func weekly(
        closed: Day, anchor: WeeklyPublishAnchor, today: Day, clock: Int, publishMinutes: Int, published: Day?, runDone: (Day) -> Bool
    ) -> WeeklyPublishDecision? {
        let next = closed.adding(days: C.daysPerWeek)
        guard !isPublished(closed, published: published) else { return nil }
        let anchorDay = anchor.day
        let catchUp = max(next, anchorDay.adding(days: 1))
        guard anchorDay <= today, today <= catchUp else { return nil }
        if anchor.isRun, runDone(anchorDay) {
            return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: anchor.isLong ? .long : .run)
        }
        guard today != anchorDay || today == catchUp || clock >= publishMinutes else { return nil }
        return WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time)
    }

    private static func isPublished(_ closed: Day, published: Day?) -> Bool {
        guard let published else { return false }
        return published.mainISOWeekStart >= closed.adding(days: C.daysPerWeek).mainISOWeekStart
    }

    static func runDone(planned: TrainerDayKind?, hasRunPlan: Bool, runMeters: [Double]) -> Bool {
        guard runMeters.contains(where: { $0 > 0 }) else { return false }
        guard hasRunPlan else { return true }
        return planned.map { $0 != .off } ?? false
    }
}
