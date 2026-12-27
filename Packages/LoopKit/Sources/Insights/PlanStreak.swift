import Foundation
import LoopCore

private typealias C = PlanStreakConstants

public enum PlanStreak {
    public static func weeks(plan: TrainerPlan, history: TrainerHistory, strength: PlanStrengthSchedule, today: Day) -> [PlanWeekResult] {
        let last = lastActiveDay(plan)
        return plan.weeks
            .filter { week in week.start <= today && (last.map { week.start <= $0 } ?? true) }
            .filter { week in !isCut(week, last: last) || !activeWorkouts(week, plan: plan, last: last).isEmpty }
            .sorted { $0.index < $1.index }
            .map { week($0, plan: plan, history: history, strength: strength, today: today) }
    }

    public static func week(_ week: TrainerWeek, plan: TrainerPlan, history: TrainerHistory, strength: PlanStrengthSchedule, today: Day) -> PlanWeekResult {
        let last = lastActiveDay(plan)
        let days = activeDays(week, last: last)
        let end = days[days.count - 1]
        let isClosed = end < today
        let statusDay = isClosed ? end : today
        let workouts = activeWorkouts(week, plan: plan, last: last)
        let required = workouts.filter { $0.kind != .optionalEasy }
        let planned = workouts.isEmpty && !isCut(week, last: last) ? week.plannedMeters : required.reduce(0) { $0 + $1.totalMeters }
        let runs = history.runs.filter { days.contains($0.day) }
        let done = runs.reduce(0) { $0 + $1.meters }
        let strong = strongOutcome(workouts, plan: plan, history: history, statusDay: statusDay, today: today)
        let raceDay = plan.target.kind == .race ? plan.target.date : nil
        let strengthByDay = strengthByDay(strength, days: days, raceDay: raceDay)
        let strengthPlanned = strengthByDay.values.reduce(0, +)
        let strengthCredits = StrengthTally.credits(done: history.strengthDoneCounts.filter { days.contains($0.key) }, planned: strengthByDay)
        let strengthDone = min(strengthPlanned, strengthCredits.values.reduce(0, +))
        let strengthNeeded = Int((Double(strengthPlanned) * C.strengthShare).rounded(.up))
        let volumeOK = planned <= 0 || done >= planned * C.volumeShare
        let counts = volumeOK && strong.missed == 0 && strong.pending == 0 && strengthDone >= strengthNeeded
        let remaining = required.filter { workout in workout.day >= today && !runs.contains { $0.day == workout.day } }.reduce(0) { $0 + $1.totalMeters }
        var gaps: [PlanWeekGap] = []
        if !isClosed {
            if strong.longPending { gaps.append(.long) }
            if strong.qualityPending > 0 { gaps.append(.quality(strong.qualityPending)) }
            if strengthNeeded > strengthDone { gaps.append(.strength(strengthNeeded - strengthDone)) }
            let short = planned * C.volumeShare - done - remaining
            if short > 0 { gaps.append(.kilometers(short / C.metersPerKilometer)) }
        }
        return PlanWeekResult(
            index: week.index, start: week.start, phase: week.phase, isLight: isLight(week, plan: plan), isClosed: isClosed,
            plannedMeters: planned, doneMeters: done,
            strongOnTarget: strong.onTarget, strongMissed: strong.missed, strongPending: strong.pending, longClosed: strong.longClosed,
            strengthDone: strengthDone, strengthPlanned: strengthPlanned,
            counts: counts, canStillCount: strong.missed == 0 && (isClosed ? counts : true), gaps: gaps,
            score: score(start: week.start, runs: runs, planned: planned, done: done, strengthDone: strengthDone, strengthPlanned: strengthPlanned, history: history)
        )
    }

    public static func isLight(_ week: TrainerWeek, plan: TrainerPlan) -> Bool {
        week.isRecovery || week.lightKind != nil || plan.lightWeeks.contains(week.start) || plan.earlyLightWeeks[week.start] != nil
    }

    public static func merged(_ stored: [PlanStreakWeek], with results: [PlanWeekResult]) -> [PlanStreakWeek] {
        var byStart = Dictionary(stored.map { ($0.start, $0) }, uniquingKeysWith: combine)
        for result in results where result.isClosed {
            let fresh = PlanStreakWeek(start: result.start, counted: result.counts, score: result.score?.value)
            byStart[result.start] = byStart[result.start].map { combine($0, fresh) } ?? fresh
        }
        return byStart.values.sorted { $0.start < $1.start }
    }

    public static func summary(_ ledger: [PlanStreakWeek]) -> PlanStreakSummary {
        var record = 0
        var run = 0
        for week in ledger.sorted(by: { $0.start < $1.start }) {
            run = week.counted ? run + 1 : 0
            record = max(record, run)
        }
        return PlanStreakSummary(current: run, record: record)
    }

    public static func scoreBars(_ ledger: [PlanStreakWeek], shown start: Day, score: Int?) -> [PlanScoreBar] {
        var values = Dictionary(ledger.compactMap { week in week.score.map { (week.start, $0) } }, uniquingKeysWith: max)
        if let score { values[start] = score }
        let ordered = values.filter { $0.key <= start }.sorted { $0.key < $1.key }
        return ordered.indices.suffix(C.historyWeeks).map { index in
            let previous = ordered[max(0, index - C.historyWeeks + 1)..<index].map(\.value)
            return PlanScoreBar(
                start: ordered[index].key, value: ordered[index].value, isShown: ordered[index].key == start,
                isAboveExpected: isAboveExpected(ordered[index].value, previous: previous)
            )
        }
    }

    public static func isAboveExpected(_ score: Int, previous: [Int]) -> Bool {
        guard previous.count >= C.aboveExpectedMinimumWeeks else { return false }
        let mean = Double(previous.reduce(0, +)) / Double(previous.count)
        return Double(score) - mean >= C.aboveExpectedMargin
    }

    static func lastActiveDay(_ plan: TrainerPlan) -> Day? {
        [plan.endedOn, plan.target.date].compactMap { $0 }.min()
    }

    static func strengthPlanned(_ schedule: PlanStrengthSchedule, days: [Day], raceDay: Day? = nil) -> Int {
        strengthByDay(schedule, days: days, raceDay: raceDay).values.reduce(0, +)
    }

    private static func strengthByDay(_ schedule: PlanStrengthSchedule, days: [Day], raceDay: Day?) -> [Day: Int] {
        Dictionary(uniqueKeysWithValues: days.map { day in
            let mfit = schedule.pauses.covers(day) ? 0 : schedule.mfit.filter { $0.weekday == day.isoWeekday }.count
            return (day, mfit + (schedule.plan?.countedSessions(on: day, raceDay: raceDay).count ?? 0))
        })
    }

    private static func activeDays(_ week: TrainerWeek, last: Day?) -> [Day] {
        let days = (0..<C.daysPerWeek).map { week.start.adding(days: $0) }
        let active = days.filter { day in last.map { day <= $0 } ?? true }
        return active.isEmpty ? [week.start] : active
    }

    private static func isCut(_ week: TrainerWeek, last: Day?) -> Bool {
        last.map { $0 < week.start.adding(days: C.daysPerWeek - 1) } ?? false
    }

    private static func activeWorkouts(_ week: TrainerWeek, plan: TrainerPlan, last: Day?) -> [TrainerWorkout] {
        let days = activeDays(week, last: last)
        return plan.workouts.filter { days.contains($0.day) && $0.kind != .off }
    }

    private static func combine(_ first: PlanStreakWeek, _ second: PlanStreakWeek) -> PlanStreakWeek {
        let score = [first.score, second.score].compactMap { $0 }.max()
        return PlanStreakWeek(start: first.start, counted: first.counted || second.counted, score: score)
    }

    private struct StrongOutcome {
        var onTarget = 0
        var missed = 0
        var qualityPending = 0
        var longPending = false
        var longClosed: Bool?
        var pending: Int { qualityPending + (longPending ? 1 : 0) }
    }

    private static func strongOutcome(_ workouts: [TrainerWorkout], plan: TrainerPlan, history: TrainerHistory, statusDay: Day, today: Day) -> StrongOutcome {
        var outcome = StrongOutcome()
        for workout in workouts where workout.kind == .threshold || workout.kind == .vo2max {
            switch TrainerEngine.status(of: workout, history: history, today: statusDay, plan: plan).status {
            case .done: outcome.onTarget += 1
            case .planned, .today: outcome.qualityPending += 1
            default: outcome.missed += 1
            }
        }
        for workout in workouts where workout.kind == .long {
            let hasRun = TrainerEngine.matchedRun(for: workout, plan: plan, history: history, today: statusDay) != nil
            if workout.day > statusDay || (statusDay == today && !hasRun) {
                outcome.longPending = true
                continue
            }
            let closed = TrainerEngine.longClosed(workout, plan: plan, history: history, today: statusDay)
            outcome.longClosed = (outcome.longClosed ?? true) && closed
            if closed { outcome.onTarget += 1 } else { outcome.missed += 1 }
        }
        return outcome
    }

    static func score(
        start: Day, runs: [TrainerRun], planned: Double, done: Double, strengthDone: Int, strengthPlanned: Int, history: TrainerHistory
    ) -> PlanWeekScore? {
        let scores = runs.filter { !$0.isFree }.compactMap(\.score)
        let execution = scores.isEmpty ? nil : Double(scores.reduce(0, +)) / Double(scores.count)
        let volume = planned > 0 ? min(1, done / planned) * C.fullScore : nil
        let strength = strengthPlanned > 0 ? min(1, Double(strengthDone) / Double(strengthPlanned)) * C.fullScore : nil
        let sleep = sleep(start: start, history: history)
        let parts: [(Double?, Double)] = [
            (execution, C.executionWeight), (volume, C.volumeWeight), (strength, C.strengthWeight), (sleep?.score, C.sleepWeight),
        ]
        let present = parts.compactMap { value, weight in value.map { ($0, weight) } }
        let weights = present.reduce(0) { $0 + $1.1 }
        guard weights > 0 else { return nil }
        let value = present.reduce(0) { $0 + $1.0 * $1.1 } / weights
        return PlanWeekScore(
            value: Int(value.rounded()),
            execution: execution.map { Int($0.rounded()) },
            volumePercent: planned > 0 ? Int((done / planned * C.fullScore).rounded()) : nil,
            strengthDone: strengthDone, strengthPlanned: strengthPlanned,
            sleepSeconds: sleep?.seconds, sleepScore: sleep.map { Int($0.score.rounded()) }
        )
    }

    static func sleep(start: Day, history: TrainerHistory) -> (seconds: Double, score: Double)? {
        let week = (0..<C.daysPerWeek).compactMap { history.sleepSeconds[start.adding(days: $0)] }.filter { $0 > 0 }.map(Double.init)
        let baseline = (1...C.sleepBaselineDays).compactMap { history.sleepSeconds[start.adding(days: -$0)] }.filter { $0 > 0 }.map(Double.init)
        guard week.count >= C.sleepMinimumWeekDays, baseline.count >= C.sleepMinimumBaselineDays else { return nil }
        let average = week.reduce(0, +) / Double(week.count)
        let reference = baseline.reduce(0, +) / Double(baseline.count)
        let deficit = max(0, reference - average)
        let score = min(C.fullScore, max(0, C.fullScore - deficit / C.sleepMargin * C.sleepMarginPoints))
        return (average, score)
    }
}
