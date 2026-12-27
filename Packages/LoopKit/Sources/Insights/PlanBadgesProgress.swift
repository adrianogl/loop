import Foundation
import LoopCore

private typealias C = PlanBadgesConstants
private typealias T = PlanBadgesText

extension PlanBadges {
    static func weekBadges(plan: TrainerPlan, weeks: [PlanWeekResult], storedWeeks: [PlanStreakWeek], runs: [TrainerRun], block: String) -> [PlanBadge] {
        let starts = Set(plan.weeks.map(\.start))
        let ledger = PlanStreak.merged(storedWeeks, with: weeks).filter { starts.contains($0.start) }
        let closed = Set(ledger.map(\.start))
        let last = PlanStreak.lastActiveDay(plan)
        let pending = plan.weeks.filter { week in !closed.contains(week.start) && last.map { week.start <= $0 } ?? true }
        let lostWeek = weeks.contains { !$0.isClosed && !$0.canStillCount }
        let streaks = lengths(ledger) { $0.counted }
        let scores = lengths(ledger) { ($0.score ?? 0) >= C.steadyScore }
        let streak = lostWeek ? 0 : streaks.last ?? 0
        let planWeeks = plan.weeks.count
        func earned(_ index: Int?, _ kind: PlanBadgeKind, _ id: String, _ title: String) -> PlanBadgeEarned? {
            index.map { position in
                let start = ledger[position].start
                let end = start.adding(days: PlanStreakConstants.daysPerWeek - 1)
                let day = last.map { min($0, end) } ?? end
                let longest = runs.filter { $0.day >= start && $0.day <= day }.max { $0.meters < $1.meters }
                return PlanBadgeEarned(id: id, block: block, kind: kind, title: title, day: day, activityId: longest?.activityId)
            }
        }
        var badges = C.streakMilestones.filter { $0 <= planWeeks }.map { goal in
            let badgeId = id(.planStreak, String(goal))
            let title = T.streak(goal)
            return PlanBadge(
                id: badgeId, kind: .planStreak, title: title,
                earned: earned(streaks.firstIndex { $0 >= goal }, .planStreak, badgeId, title),
                progress: PlanBadgeProgress(done: min(streak, goal), total: goal, nextDay: nil),
                isOpen: streak + pending.count - (lostWeek ? 1 : 0) >= goal
            )
        }
        let greatId = id(.weekScore, String(C.greatScore))
        badges.append(PlanBadge(
            id: greatId, kind: .weekScore, title: T.greatWeek,
            earned: earned(ledger.firstIndex { ($0.score ?? 0) >= C.greatScore }, .weekScore, greatId, T.greatWeek),
            progress: nil, isOpen: !pending.isEmpty, bestScore: ledger.compactMap(\.score).max()
        ))
        if planWeeks >= C.steadyWeeks {
            let steadyId = id(.weekScore, "\(C.steadyScore)x\(C.steadyWeeks)")
            let done = scores.last ?? 0
            badges.append(PlanBadge(
                id: steadyId, kind: .weekScore, title: T.steadyWeeks,
                earned: earned(scores.firstIndex { $0 >= C.steadyWeeks }, .weekScore, steadyId, T.steadyWeeks),
                progress: PlanBadgeProgress(done: min(done, C.steadyWeeks), total: C.steadyWeeks, nextDay: nil),
                isOpen: done + pending.count >= C.steadyWeeks
            ))
        }
        return badges
    }

    static func finishBadges(plan: TrainerPlan, weeks: [PlanWeekResult], history: TrainerHistory, block: String, today: Day) -> [PlanBadge] {
        func badge(_ parameter: String, _ title: String, last: Day, isDone: Bool, isOpen: Bool) -> PlanBadge {
            let badgeId = id(.planDone, parameter)
            let run = history.runs.filter { $0.day == last }.max { $0.meters < $1.meters }
            return PlanBadge(
                id: badgeId, kind: .planDone, title: title,
                earned: isDone ? PlanBadgeEarned(id: badgeId, block: block, kind: .planDone, title: title, day: last, activityId: run?.activityId) : nil,
                progress: nil, isOpen: isOpen, dueDay: last
            )
        }
        let records = plan.cycleRecords.map { record in
            badge(record.first.iso, T.cycleDone(record.number), last: record.last, isDone: record.doneShare >= C.finishShare, isOpen: false)
        }
        guard let first = plan.firstDay, let last = finishDay(plan) else { return records }
        let own = weeks.filter { week in week.isClosed && week.start >= first }
        let planned = own.reduce(0) { $0 + $1.plannedMeters }
        let done = own.reduce(0) { $0 + $1.doneMeters }
        let stopped = plan.endedOn.map { $0 < last } ?? false
        let isOver = today > last
        return records + [badge(
            first.iso, finishTitle(plan), last: last,
            isDone: isOver && !stopped && planned > 0 && done >= planned * C.finishShare, isOpen: !isOver && !stopped
        )]
    }

    public static func finished(_ plan: TrainerPlan, doneShare: Double, nextStart: Day, today: Day) -> PlanBadgeEarned? {
        guard let first = plan.firstDay, let last = finishDay(plan), nextStart > last, doneShare >= C.finishShare,
              plan.endedOn.map({ $0 >= last }) ?? true else { return nil }
        return PlanBadgeEarned(
            id: id(.planDone, first.iso), block: blockKey(plan), kind: .planDone, title: finishTitle(plan), day: min(last, today), activityId: nil
        )
    }

    private static func finishDay(_ plan: TrainerPlan) -> Day? { plan.target.date ?? plan.lastDay }

    private static func finishTitle(_ plan: TrainerPlan) -> String {
        plan.cycle?.continuous == true ? T.cycleDone(plan.cycleNumber) : T.planDone
    }

    private static func lengths(_ ledger: [PlanStreakWeek], matches: (PlanStreakWeek) -> Bool) -> [Int] {
        var length = 0
        var previous: Day?
        return ledger.map { week in
            let follows = previous.map { $0.adding(days: PlanStreakConstants.daysPerWeek) == week.start } ?? true
            length = matches(week) ? (follows ? length + 1 : 1) : 0
            previous = week.start
            return length
        }
    }
}
