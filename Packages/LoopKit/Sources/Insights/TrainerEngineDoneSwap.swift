import Foundation
import LoopCore
import WorkoutAnalysis

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func detectedDoneSwap(
        _ plan: TrainerPlan, draft: TrainerReorderDraft, history: TrainerHistory, today: Day, kept: Set<Day> = []
    ) -> TrainerDoneSwap? {
        let week = weekWorkouts(plan, week: draft.week)
        guard activeRequests(of: plan, today: today).isEmpty, !week.contains(where: { $0.kind == .race }) else { return nil }
        for planned in week.reversed() where planned.day <= today && !kept.contains(planned.day) && !plan.replacedDays.contains(planned.day) {
            guard let run = dayRun(history.runs, on: planned.day),
                  hostedWorkout(on: planned.day, plan: plan, history: history, today: today) == nil,
                  !history.runs.contains(where: { $0.day == planned.day && fits($0, planned) }),
                  let source = doneSource(run, planned: planned, plan: plan, draft: draft) else { continue }
            return doneSwap(plan, draft: draft, on: planned.day, choice: .workout(source), history: history, today: today)
        }
        return nil
    }

    public static func doneOptions(_ draft: TrainerReorderDraft) -> [TrainerDoneOption] {
        let placed = draft.slots.map { day, source in (day, source) }
        let outside = draft.tray.map { ($0.day, $0) }
        return (placed + outside).sorted { $0.0 < $1.0 }.compactMap { day, source in
            guard var workout = draft.workouts[source] else { return nil }
            workout.day = day
            return TrainerDoneOption(source: source, workout: workout)
        }
    }

    public static func doneSwap(
        _ plan: TrainerPlan, draft: TrainerReorderDraft, on day: Day, choice: TrainerDoneChoice, history: TrainerHistory, today: Day
    ) -> TrainerDoneSwap? {
        guard day <= today, day.isoWeekStart == draft.week, !draft.days.contains(day), history.runs.contains(where: { $0.day == day }),
              let planned = plan.workouts.first(where: { $0.day == day }), planned.kind != .race else { return nil }
        var base = draft
        var hole: Day?
        if let source = choice.source {
            guard draft.workouts[source] != nil else { return nil }
            hole = base.slot(of: source)
            if let hole { base.slots[hole] = nil }
            base.tray.removeAll { $0 == source }
        }
        base.doneChoices[day] = choice
        let replaced = planned.kind == .off ? nil : planned
        let source = TrainerReorderSource.planned(day)
        if let replaced {
            base.workouts[source] = replaced
            base.tray.append(source)
            base = placing(replaced, source: source, in: base, hole: hole, plan: plan, history: history, today: today)
        }
        return TrainerDoneSwap(
            day: day, choice: choice, done: doneWorkout(choice, on: day, draft: base), replaced: replaced,
            target: replaced == nil ? nil : base.slot(of: source),
            longMove: movedLong(from: draft, to: base), draft: base
        )
    }

    static func doneWorkout(_ choice: TrainerDoneChoice, on day: Day, draft: TrainerReorderDraft) -> TrainerWorkout? {
        guard let source = choice.source else { return reorderOff(day) }
        guard var workout = draft.workouts[source] else { return nil }
        workout.day = day
        if source.day != day { workout.edited = true }
        return workout
    }

    private static func doneSource(_ run: TrainerRun, planned: TrainerWorkout, plan: TrainerPlan, draft: TrainerReorderDraft) -> TrainerReorderSource? {
        guard planned.kind != .race else { return nil }
        let placed = draft.days.sorted().compactMap { day in draft.slots[day].flatMap { source in draft.workout(on: day).map { (source, $0) } } }
        let missed = draft.tray.filter(draft.missed.contains).compactMap { source in draft.workouts[source].map { (source, $0) } }
        let isLongEnough = { (candidate: (TrainerReorderSource, TrainerWorkout)) in run.meters >= candidate.1.totalMeters * C.doneSwapShare }
        if run.kind == .easy {
            guard isStrong(planned.kind) || planned.kind == .off, !hasHiddenEffort(run, plan: plan) else { return nil }
            return (placed + missed).filter(isLongEnough).first { _, workout in
                C.missedDisplaceableKinds.contains(workout.kind) && (planned.kind != .off || workout.day == planned.day.adding(days: 1))
            }?.0
        }
        guard run.kind == .long || !C.qualityKinds.contains(planned.kind) else { return nil }
        return placed.filter(isLongEnough).first { fits(run, $0.1) }?.0
    }

    private static func hasHiddenEffort(_ run: TrainerRun, plan: TrainerPlan) -> Bool {
        if let zones = run.zoneSeconds, zones.dropFirst(C.doneSwapEasyZones).reduce(0, +) >= C.doneSwapHardSeconds { return true }
        guard run.meters > 0 else { return false }
        return run.seconds / run.meters * C.metersPerKilometer < (plan.paces.easy + plan.paces.threshold) / 2
    }

    private static func placing(
        _ workout: TrainerWorkout, source: TrainerReorderSource, in base: TrainerReorderDraft, hole: Day?,
        plan: TrainerPlan, history: TrainerHistory, today: Day
    ) -> TrainerReorderDraft {
        let strong = isStrong(workout.kind)
        let targets = hole.map { [$0] } ?? base.days.filter { day in
            guard let occupant = base.workout(on: day) else { return true }
            return strong && C.missedDisplaceableKinds.contains(occupant.kind)
        }
        let direct = targets.map { day in
            var next = base
            next.place(source, on: day)
            return next
        }
        let safe = direct.flatMap { [$0] + swaps($0) }.filter { separatesHardDays($0, plan: plan, history: history, today: today) }
        let best = safe.min { cost($0, from: base, source: source).lexicographicallyPrecedes(cost($1, from: base, source: source)) }
        return best ?? (strong ? base : direct.first ?? base)
    }

    private static func swaps(_ draft: TrainerReorderDraft) -> [TrainerReorderDraft] {
        draft.days.enumerated().flatMap { index, first in
            draft.days.dropFirst(index + 1).compactMap { second in
                var next = draft
                if let source = draft.slots[first] {
                    next.place(source, on: second)
                } else if let source = draft.slots[second] {
                    next.place(source, on: first)
                } else {
                    return nil
                }
                return next
            }
        }
    }

    private static func separatesHardDays(_ draft: TrainerReorderDraft, plan: TrainerPlan, history: TrainerHistory, today: Day) -> Bool {
        draft.days.allSatisfy { day in
            guard C.reorderHardKinds.contains(draft.workout(on: day)?.kind ?? .off) else { return true }
            return keepsHardDaysApart(plan, draft: draft, around: day, history: history, today: today)
        }
    }

    private static func cost(_ draft: TrainerReorderDraft, from base: TrainerReorderDraft, source: TrainerReorderSource) -> [Int] {
        let changed = draft.days.filter { draft.slots[$0] != base.slots[$0] }.count
        return [draft.tray.count, changed, draft.slot(of: source).map { base.today.days(until: $0) } ?? 0]
    }

    private static func movedLong(from before: TrainerReorderDraft, to after: TrainerReorderDraft) -> Day? {
        guard let long = before.slots.values.first(where: { before.workouts[$0]?.kind == .long }), let day = after.slot(of: long),
              day != before.slot(of: long) else { return nil }
        return day
    }
}
