import Foundation
import LoopCore

private typealias C = PhaseChallengeHistoryConstants

public enum PhaseChallengeHistory {
    public static func recording(
        _ stored: [PhaseChallengeWeek], current: PhaseChallenge?, plan: TrainerPlan?, history: TrainerHistory, today: Day, now: Date
    ) -> [PhaseChallengeWeek] {
        var byStart = Dictionary(stored.map { ($0.weekStart, $0) }, uniquingKeysWith: combine)
        for (start, week) in byStart where end(of: start) < today {
            byStart[start] = closing(week, plan: plan, history: history, today: today, now: now)
        }
        if let current, !current.ticks.isEmpty, end(of: current.weekStart) >= today {
            let index = plan?.weeks.first { $0.start == current.weekStart }?.number
            let fresh = PhaseChallengeWeek(
                key: current.key, weekStart: current.weekStart, weekIndex: index, phase: current.phase, kind: current.kind,
                heartRateCeiling: current.heartRateCeiling, evidence: current.evidence, ticks: current.ticks, isClosed: false, recordedAt: now
            )
            if byStart[current.weekStart].map({ !sameResult($0, fresh) }) ?? true { byStart[current.weekStart] = fresh }
        }
        return byStart.values.sorted { $0.weekStart < $1.weekStart }
    }

    public static func merged(_ weeks: [PhaseChallengeWeek]) -> [PhaseChallengeWeek] {
        Dictionary(weeks.map { ($0.weekStart, $0) }, uniquingKeysWith: combine).values.sorted { $0.weekStart < $1.weekStart }
    }

    public static func closed(_ weeks: [PhaseChallengeWeek]) -> [PhaseChallengeWeek] {
        merged(weeks).filter { $0.isClosed && !$0.ticks.isEmpty }
    }

    public static func tally(_ weeks: [PhaseChallengeWeek]) -> PhaseChallengeTally {
        let closed = closed(weeks)
        let done = closed.filter(\.isDone).count
        let streak = closed.reversed().prefix { $0.isDone }.count
        return PhaseChallengeTally(done: done, missed: closed.count - done, streak: streak)
    }

    private static func closing(_ week: PhaseChallengeWeek, plan: TrainerPlan?, history: TrainerHistory, today: Day, now: Date) -> PhaseChallengeWeek? {
        let last = end(of: week.weekStart)
        if week.isClosed && today > last.adding(days: C.closingGraceDays) { return week }
        guard let plan, plan.weeks.contains(where: { $0.start == week.weekStart }) else { return week.isClosed ? week : nil }
        let computed = PhaseChallenges.ticks(
            week.kind, plan: plan, history: history, start: week.weekStart, statusDay: last, today: last.adding(days: 1), ceiling: week.heartRateCeiling
        )
        let ticks = computed.map { tick in week.ticks.first { $0.day == tick.day && $0.state == .done } ?? tick }
        if week.isClosed && ticks == week.ticks { return week }
        return PhaseChallengeWeek(
            key: week.key, weekStart: week.weekStart, weekIndex: week.weekIndex, phase: week.phase, kind: week.kind,
            heartRateCeiling: week.heartRateCeiling, evidence: week.evidence, ticks: ticks, isClosed: true, recordedAt: now
        )
    }

    private static func end(of start: Day) -> Day {
        start.adding(days: PhaseChallengeConstants.daysPerWeek - 1)
    }

    private static func sameResult(_ lhs: PhaseChallengeWeek, _ rhs: PhaseChallengeWeek) -> Bool {
        lhs.key == rhs.key && lhs.weekIndex == rhs.weekIndex && lhs.phase == rhs.phase && lhs.kind == rhs.kind
            && lhs.heartRateCeiling == rhs.heartRateCeiling && lhs.evidence == rhs.evidence && lhs.ticks == rhs.ticks && lhs.isClosed == rhs.isClosed
    }

    private static func combine(_ first: PhaseChallengeWeek, _ second: PhaseChallengeWeek) -> PhaseChallengeWeek {
        let base = isPreferred(first, over: second) ? first : second
        let other = base == first ? second : first
        let ticks = base.ticks.map { tick in
            guard other.kind == base.kind, let match = other.ticks.first(where: { $0.day == tick.day }), rank(match.state) > rank(tick.state) else { return tick }
            return match
        }
        return PhaseChallengeWeek(
            key: base.key, weekStart: base.weekStart, weekIndex: base.weekIndex, phase: base.phase, kind: base.kind,
            heartRateCeiling: base.heartRateCeiling, evidence: base.evidence, ticks: ticks, isClosed: base.isClosed,
            recordedAt: max(first.recordedAt, second.recordedAt)
        )
    }

    private static func isPreferred(_ first: PhaseChallengeWeek, over second: PhaseChallengeWeek) -> Bool {
        if first.isClosed != second.isClosed { return first.isClosed }
        if first.doneCount != second.doneCount { return first.doneCount > second.doneCount }
        if first.recordedAt != second.recordedAt { return first.recordedAt > second.recordedAt }
        return first.key >= second.key
    }

    private static func rank(_ state: PhaseChallengeTickState) -> Int {
        switch state {
        case .pending: 0
        case .failed: 1
        case .done: 2
        }
    }
}
