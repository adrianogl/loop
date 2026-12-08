import Foundation
import TrainingCore

private typealias C = PhaseChallengeConstants

public enum PhaseChallenges {
    public static func state(
        plan: TrainerPlan, history: TrainerHistory, today: Day, heartRateCeiling: Int?, completed: Set<String>,
        heartRateCeilings: [Day: Int] = [:]
    ) -> PhaseChallengeState {
        let ceiling = { (start: Day) in heartRateCeilings[start] ?? heartRateCeiling }
        if let last = PlanStreak.lastActiveDay(plan), today > last { return PhaseChallengeState(current: nil, completed: completed) }
        let weeks = plan.weeks.sorted { $0.start < $1.start }
        guard let position = weeks.firstIndex(where: { $0.start == today.isoWeekStart }) else {
            return PhaseChallengeState(current: nil, completed: completed)
        }
        let week = weeks[position]
        var first = position
        while first > 0, weeks[first - 1].phase == week.phase { first -= 1 }
        var last = position
        while last < weeks.count - 1, weeks[last + 1].phase == week.phase { last += 1 }
        let phaseWeeks = Array(weeks[first...last])
        let phaseKey = [PlanBadges.blockKey(plan), week.phase.rawValue, weeks[first].start.iso].joined(separator: C.keySeparator)
        let available = PhaseChallengeKind.allCases.filter { kind in
            phaseWeeks.contains { !workouts(kind, plan: plan, start: $0.start).isEmpty } && (kind != .easyHeartRate || heartRateCeiling != nil)
        }
        var done = Set<String>()
        var anchor = weeks[first].start
        for closed in weeks[first..<position] {
            let excluded = Set(done.compactMap { key(phaseKey, $0) })
            guard let kind = pick(available.filter { !excluded.contains($0) }, plan: plan, history: history, anchor: anchor, ceiling: ceiling(anchor)) else { continue }
            let end = closed.start.adding(days: C.daysPerWeek - 1)
            let marks = ticks(kind, plan: plan, history: history, start: closed.start, statusDay: end, today: end.adding(days: 1), ceiling: ceiling(closed.start))
            if !marks.isEmpty, marks.allSatisfy({ $0.state == .done }) {
                done.insert(phaseKey + C.keySeparator + kind.rawValue)
                anchor = closed.start.adding(days: C.daysPerWeek)
            }
        }
        let excluded = Set(done.compactMap { key(phaseKey, $0) })
        guard let kind = pick(available.filter { !excluded.contains($0) }, plan: plan, history: history, anchor: anchor, ceiling: ceiling(anchor)) else {
            return PhaseChallengeState(current: nil, completed: completed.union(done))
        }
        let end = week.start.adding(days: C.daysPerWeek - 1)
        let current = PhaseChallenge(
            key: phaseKey + C.keySeparator + kind.rawValue, kind: kind, phase: week.phase,
            heartRateCeiling: kind == .easyHeartRate ? ceiling(week.start) : nil,
            evidence: evidence(kind, plan: plan, history: history, anchor: anchor, ceiling: ceiling(anchor)),
            weekStart: week.start,
            ticks: ticks(kind, plan: plan, history: history, start: week.start, statusDay: today, today: today, ceiling: ceiling(week.start)),
            daysLeft: today.days(until: end) + 1
        )
        return PhaseChallengeState(current: current, completed: completed.union(done))
    }

    private static func key(_ phaseKey: String, _ entry: String) -> PhaseChallengeKind? {
        guard entry.hasPrefix(phaseKey + C.keySeparator) else { return nil }
        return PhaseChallengeKind(rawValue: String(entry.dropFirst(phaseKey.count + C.keySeparator.count)))
    }

    private static func pick(_ kinds: [PhaseChallengeKind], plan: TrainerPlan, history: TrainerHistory, anchor: Day, ceiling: Int?) -> PhaseChallengeKind? {
        let scored = kinds.map { ($0, evidence($0, plan: plan, history: history, anchor: anchor, ceiling: ceiling)) }.filter { $0.1.flagged > 0 }
        return scored.max { lhs, rhs in
            if lhs.1.flagged != rhs.1.flagged { return lhs.1.flagged < rhs.1.flagged }
            let left = Double(lhs.1.flagged) / Double(max(lhs.1.total, 1))
            let right = Double(rhs.1.flagged) / Double(max(rhs.1.total, 1))
            if left != right { return left < right }
            return (kinds.firstIndex(of: lhs.0) ?? 0) > (kinds.firstIndex(of: rhs.0) ?? 0)
        }?.0
    }

    static func evidence(_ kind: PhaseChallengeKind, plan: TrainerPlan, history: TrainerHistory, anchor: Day, ceiling: Int?) -> PhaseChallengeEvidence {
        let from = anchor.adding(days: -C.windowDays)
        let runs = history.runs.filter { $0.day >= from && $0.day < anchor }
        switch kind {
        case .easyHeartRate:
            guard let ceiling else { return PhaseChallengeEvidence(flagged: 0, total: 0) }
            let measured = runs.filter { $0.kind == .easy && $0.averageHeartRate != nil }
            return PhaseChallengeEvidence(flagged: measured.filter { ($0.averageHeartRate ?? 0).rounded() > Double(ceiling) }.count, total: measured.count)
        case .qualityOnTarget:
            let measured = runs.filter { ($0.activeTotal ?? 0) > 0 }
            return PhaseChallengeEvidence(flagged: measured.filter { ($0.activeOnTarget ?? 0) < ($0.activeTotal ?? 0) }.count, total: measured.count)
        case .longComplete:
            let statusDay = anchor.adding(days: -1)
            let longs = plan.workouts.filter { $0.kind == .long && $0.day >= from && $0.day < anchor }
                .filter { TrainerEngine.matchedRun(for: $0, plan: plan, history: history, today: statusDay) != nil }
            let flagged = longs.filter { !TrainerEngine.longClosed($0, plan: plan, history: history, today: statusDay) }.count
            return PhaseChallengeEvidence(flagged: flagged, total: longs.count)
        }
    }

    private static func workouts(_ kind: PhaseChallengeKind, plan: TrainerPlan, start: Day) -> [TrainerWorkout] {
        let end = start.adding(days: C.daysPerWeek - 1)
        return plan.workouts.filter { workout in
            guard workout.day >= start && workout.day <= end else { return false }
            switch kind {
            case .easyHeartRate: return workout.kind == .easy
            case .qualityOnTarget: return workout.kind == .threshold || workout.kind == .vo2max
            case .longComplete: return workout.kind == .long
            }
        }.sorted { $0.day < $1.day }
    }

    static func ticks(
        _ kind: PhaseChallengeKind, plan: TrainerPlan, history: TrainerHistory, start: Day, statusDay: Day, today: Day, ceiling: Int?
    ) -> [PhaseChallengeTick] {
        workouts(kind, plan: plan, start: start).map { workout in
            let run = workout.day <= statusDay ? TrainerEngine.matchedRun(for: workout, plan: plan, history: history, today: statusDay) : nil
            let heartRate = run?.averageHeartRate.map { Int($0.rounded()) }
            guard let run, workout.day <= statusDay else {
                let pending = workout.day > statusDay || workout.day >= today
                return PhaseChallengeTick(day: workout.day, state: pending ? .pending : .failed, heartRate: nil, activityId: nil)
            }
            let ok: Bool
            switch kind {
            case .easyHeartRate: ok = heartRate.map { $0 <= (ceiling ?? 0) } ?? false
            case .qualityOnTarget: ok = TrainerEngine.status(of: workout, history: history, today: statusDay, plan: plan).status == .done
            case .longComplete: ok = TrainerEngine.longClosed(workout, plan: plan, history: history, today: statusDay)
            }
            return PhaseChallengeTick(day: workout.day, state: ok ? .done : .failed, heartRate: heartRate, activityId: run.activityId)
        }
    }
}
