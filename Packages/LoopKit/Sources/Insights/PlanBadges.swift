import Foundation
import LoopCore

private typealias C = PlanBadgesConstants
private typealias T = PlanBadgesText

public enum PlanBadges {
    public static func blockKey(_ plan: TrainerPlan) -> String {
        plan.weeks.map(\.start).min()?.iso ?? plan.target.name
    }

    public static func board(
        plan: TrainerPlan, history: TrainerHistory, strength: PlanStrengthSchedule, records: [PlanBadgeRecord],
        stored: [PlanBadgeEarned], storedWeeks: [PlanStreakWeek] = [], today: Day
    ) -> PlanBadgeBoard {
        let block = blockKey(plan)
        let first = plan.weeks.map(\.start).min() ?? today
        let last = PlanStreak.lastActiveDay(plan).map { min($0, today) } ?? today
        let runs = history.runs.filter { $0.day >= first && $0.day <= last }
        let weeks = PlanStreak.weeks(plan: plan, history: history, strength: strength, today: today)
        var badges = longBadges(plan: plan, runs: runs, block: block, today: today)
        badges += qualityBadges(plan: plan, history: history, block: block, today: today)
        badges += strengthBadges(plan: plan, weeks: weeks, history: history, block: block)
        badges += lightBadges(plan: plan, weeks: weeks, runs: runs, block: block)
        badges += goalBadges(plan: plan, records: records, first: first, last: last, block: block, today: today)
        badges += recordBadges(records: records, first: first, last: last, block: block)
        badges += weekBadges(plan: plan, weeks: weeks, storedWeeks: storedWeeks, runs: runs, block: block)
        badges += finishBadges(plan: plan, weeks: weeks, history: history, block: block, today: today)
        badges = keepingStored(badges, stored: stored, block: block)
        return PlanBadgeBoard(block: block, name: plan.target.name, badges: badges, next: next(badges))
    }

    static func keepingStored(_ badges: [PlanBadge], stored: [PlanBadgeEarned], block: String) -> [PlanBadge] {
        let saved = Dictionary(stored.filter { $0.block == block }.map { ($0.id, $0) }, uniquingKeysWith: earliest)
        let known = Set(badges.map(\.id))
        return badges.map { badge in
            guard let kept = saved[badge.id] else { return badge }
            let earned = badge.earned.map { earliest($0, kept) } ?? kept
            return PlanBadge(
                id: badge.id, kind: badge.kind, title: badge.title, earned: earned, progress: badge.progress, isOpen: badge.isOpen,
                dueDay: badge.dueDay, bestScore: badge.bestScore
            )
        } + saved.values.filter { !known.contains($0.id) }.sorted { $0.day < $1.day }
            .map { PlanBadge(id: $0.id, kind: $0.kind, title: $0.title, earned: $0, progress: nil, isOpen: false) }
    }

    static func next(_ badges: [PlanBadge]) -> PlanBadge? {
        badges
            .filter { $0.earned == nil && $0.isOpen && $0.progress != nil }
            .max { lhs, rhs in
                let left = lhs.progress?.share ?? 0
                let right = rhs.progress?.share ?? 0
                if left != right { return left < right }
                return (lhs.progress?.nextDay ?? C.farDay) > (rhs.progress?.nextDay ?? C.farDay)
            }
    }

    public static func newlyEarned(_ board: PlanBadgeBoard, stored: [PlanBadgeEarned]) -> [PlanBadgeEarned] {
        let known = Set(stored.filter { $0.block == board.block }.map(\.id))
        return board.badges.compactMap(\.earned).filter { !known.contains($0.id) }
    }

    public static func decoded(_ entries: [String]) -> [PlanBadgeEarned] {
        let decoder = JSONDecoder()
        let items = entries.compactMap { $0.data(using: .utf8).flatMap { try? decoder.decode(PlanBadgeEarned.self, from: $0) } }
        let unique = Dictionary(items.map { ($0.block + C.idSeparator + $0.id, $0) }, uniquingKeysWith: earliest)
        return unique.values.sorted { $0.day < $1.day }
    }

    public static func encoded(_ badge: PlanBadgeEarned) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(badge)).flatMap { String(data: $0, encoding: .utf8) }
    }

    private static func earliest(_ first: PlanBadgeEarned, _ second: PlanBadgeEarned) -> PlanBadgeEarned {
        second.day < first.day ? second : first
    }

    static func id(_ kind: PlanBadgeKind, _ parameter: String) -> String {
        kind.rawValue + C.idSeparator + parameter
    }

    private static func longBadges(plan: TrainerPlan, runs: [TrainerRun], block: String, today: Day) -> [PlanBadge] {
        let longs = plan.workouts.filter { $0.kind == .long }
        let plannedKm = longs.map { Int(($0.totalMeters / C.metersPerKilometer).rounded(.down)) }
        guard let maxKm = plannedKm.max(), let minKm = plannedKm.min() else { return [] }
        var milestones = stride(from: C.longFirstKm, through: maxKm, by: C.longStepKm).filter { $0 > minKm }
        if milestones.isEmpty { milestones = [maxKm] }
        let longDays = Set(longs.map(\.day))
        let combined = longDays.compactMap { TrainerEngine.dayRun(runs, on: $0) }
        let candidates = (runs.filter { $0.kind == .long && !longDays.contains($0.day) } + combined).sorted { $0.day < $1.day }
        let bestKm = Int(((candidates.map(\.meters).max() ?? 0) / C.metersPerKilometer).rounded(.down))
        return milestones.map { km in
            let meters = Double(km) * C.metersPerKilometer * C.longReachShare
            let badgeId = id(.long, String(km))
            let title = T.long(km)
            let earned = candidates.first { $0.meters >= meters }.map {
                PlanBadgeEarned(id: badgeId, block: block, kind: .long, title: title, day: $0.day, activityId: $0.activityId)
            }
            let nextDay = longs.filter { $0.day >= today && $0.totalMeters >= meters }.map(\.day).min()
            return PlanBadge(
                id: badgeId, kind: .long, title: title, earned: earned,
                progress: PlanBadgeProgress(done: min(bestKm, km), total: km, nextDay: nextDay), isOpen: nextDay != nil
            )
        }
    }

    private static func qualityBadges(plan: TrainerPlan, history: TrainerHistory, block: String, today: Day) -> [PlanBadge] {
        let phaseOf = Dictionary(plan.weeks.map { ($0.start, $0.phase) }, uniquingKeysWith: { first, _ in first })
        var result: [PlanBadge] = []
        for phase in TrainerPhase.allCases {
            for (kind, dayKind) in [(PlanBadgeKind.threshold, TrainerDayKind.threshold), (.vo2max, .vo2max)] {
                let workouts = plan.workouts
                    .filter { $0.kind == dayKind && phaseOf[$0.day.isoWeekStart] == phase }
                    .sorted { $0.day < $1.day }
                guard let lastWorkout = workouts.last else { continue }
                let outcomes = workouts.map { TrainerEngine.status(of: $0, history: history, today: today, plan: plan) }
                let onTarget = outcomes.filter { $0.status == .done }.count
                let failed = outcomes.contains { ![.done, .planned, .today].contains($0.status) }
                let badgeId = id(kind, phase.rawValue)
                let title = T.quality(kind, phase: phase)
                let earned = onTarget == workouts.count
                    ? PlanBadgeEarned(id: badgeId, block: block, kind: kind, title: title, day: lastWorkout.day, activityId: outcomes.last?.run?.activityId)
                    : nil
                let nextDay = zip(workouts, outcomes).first { $0.1.status == .planned || $0.1.status == .today }?.0.day
                result.append(PlanBadge(
                    id: badgeId, kind: kind, title: title, earned: earned,
                    progress: PlanBadgeProgress(done: onTarget, total: workouts.count, nextDay: nextDay), isOpen: !failed
                ))
            }
        }
        return result
    }

    private static func strengthBadges(plan: TrainerPlan, weeks: [PlanWeekResult], history: TrainerHistory, block: String) -> [PlanBadge] {
        let upToDate = weeks.filter { $0.isClosed && $0.strengthPlanned > 0 && $0.strengthDone >= $0.strengthPlanned }
        guard weeks.contains(where: { $0.strengthPlanned > 0 }) else { return [] }
        let closed = weeks.filter(\.isClosed).count
        let remaining = max(0, plan.weeks.count - closed)
        return C.strengthMilestones.filter { $0 <= plan.weeks.count }.map { milestone in
            let badgeId = id(.strength, String(milestone))
            let title = T.strength(milestone)
            let earned = upToDate.count >= milestone ? upToDate[milestone - 1] : nil
            let activity = earned.flatMap { week in
                history.strength.filter { $0.counts && $0.day >= week.start && $0.day <= week.start.adding(days: PlanStreakConstants.daysPerWeek - 1) }.max { $0.day < $1.day }
            }
            return PlanBadge(
                id: badgeId, kind: .strength, title: title,
                earned: earned.map { week in
                    PlanBadgeEarned(
                        id: badgeId, block: block, kind: .strength, title: title,
                        day: activity?.day ?? week.start.adding(days: PlanStreakConstants.daysPerWeek - 1), activityId: activity?.activityId
                    )
                },
                progress: PlanBadgeProgress(done: min(upToDate.count, milestone), total: milestone, nextDay: nil),
                isOpen: upToDate.count + remaining >= milestone
            )
        }
    }

    private static func lightBadges(plan: TrainerPlan, weeks: [PlanWeekResult], runs: [TrainerRun], block: String) -> [PlanBadge] {
        plan.weeks.filter { PlanStreak.isLight($0, plan: plan) }.sorted { $0.start < $1.start }.map { week in
            let badgeId = id(.lightWeek, week.start.iso)
            let result = weeks.first { $0.start == week.start }
            let end = week.start.adding(days: PlanStreakConstants.daysPerWeek - 1)
            let respected = result.map { $0.isClosed && $0.counts && $0.doneMeters <= $0.plannedMeters * C.lightCeilingShare } ?? false
            let longest = runs.filter { $0.day >= week.start && $0.day <= end }.max { $0.meters < $1.meters }
            let title = T.lightWeek(week.index)
            return PlanBadge(
                id: badgeId, kind: .lightWeek, title: title,
                earned: respected ? PlanBadgeEarned(id: badgeId, block: block, kind: .lightWeek, title: title, day: end, activityId: longest?.activityId) : nil,
                progress: nil, isOpen: result?.isClosed != true, dueDay: week.start
            )
        }
    }

    private static func goalBadges(plan: TrainerPlan, records: [PlanBadgeRecord], first: Day, last: Day, block: String, today: Day) -> [PlanBadge] {
        guard let distance = plan.target.distanceMeters, let goal = plan.target.goalSeconds else { return [] }
        let badgeId = id(.goal, String(Int(distance)))
        let hit = records
            .filter { $0.day >= first && $0.day <= last && abs($0.meters - distance) <= distance * C.goalDistanceTolerance && $0.seconds <= goal }
            .min { $0.day < $1.day }
        return [PlanBadge(
            id: badgeId, kind: .goal, title: T.goal,
            earned: hit.map { PlanBadgeEarned(id: badgeId, block: block, kind: .goal, title: T.goal, day: $0.day, activityId: $0.activityId) },
            progress: nil, isOpen: plan.target.date.map { today <= $0 } ?? true, dueDay: plan.target.date
        )]
    }

    private static func recordBadges(records: [PlanBadgeRecord], first: Day, last: Day, block: String) -> [PlanBadge] {
        C.recordDistances.compactMap { distance in
            guard let hit = records
                .filter({ $0.improved && $0.day >= first && $0.day <= last && abs($0.meters - distance) <= C.recordDistanceTolerance })
                .min(by: { $0.day < $1.day }) else { return nil }
            let badgeId = id(.record, String(Int(distance)))
            let title = T.record(distance)
            return PlanBadge(
                id: badgeId, kind: .record, title: title,
                earned: PlanBadgeEarned(id: badgeId, block: block, kind: .record, title: title, day: hit.day, activityId: hit.activityId),
                progress: nil, isOpen: false
            )
        }
    }
}
