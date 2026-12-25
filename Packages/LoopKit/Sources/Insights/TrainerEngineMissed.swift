import Foundation
import LoopCore
import WorkoutAnalysis

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func missedSuggestion(
        _ plan: TrainerPlan, draft: TrainerReorderDraft, history: TrainerHistory, today: Day
    ) -> TrainerMissedSuggestion? {
        let week = weekWorkouts(plan, week: draft.week)
        guard activeRequests(of: plan, today: today).isEmpty, !week.contains(where: { $0.kind == .race }) else { return nil }
        let missed = week.filter { C.missedStrongKinds.contains($0.kind) && draft.missed.contains(.planned($0.day)) }
        guard !missed.isEmpty else { return nil }
        let first = preferredQuality(plan, history: history, week: draft.week, today: today)
        let ordered = missed.sorted { rank($0.kind, first: first.kind) < rank($1.kind, first: first.kind) }
        let fit = ordered.lazy.compactMap { workout in
            missedFit(workout, plan: plan, draft: draft, first: first, history: history, today: today)
        }.first
        return TrainerMissedSuggestion(missed: missed, fit: fit)
    }

    private static func missedFit(
        _ workout: TrainerWorkout, plan: TrainerPlan, draft: TrainerReorderDraft,
        first: (kind: TrainerDayKind, reason: TrainerMissedReason), history: TrainerHistory, today: Day
    ) -> TrainerMissedFit? {
        func fit(on day: Day, reason: TrainerMissedReason) -> TrainerMissedFit? {
            var next = draft
            next.place(.planned(workout.day), on: day)
            guard keepsHardDaysApart(plan, draft: next, around: day, history: history, today: today) else { return nil }
            return TrainerMissedFit(workout: workout, target: day, displaced: draft.workout(on: day), reason: reason, draft: next)
        }
        if workout.kind == .long {
            for day in draft.days where draft.workout(on: day) == nil {
                if let found = fit(on: day, reason: .freeDay) { return found }
            }
        }
        for day in draft.days where draft.workout(on: day).map({ C.missedDisplaceableKinds.contains($0.kind) }) == true {
            if let found = fit(on: day, reason: .replacesEasy) { return found }
        }
        for day in draft.days {
            guard let occupant = draft.workout(on: day), C.qualityKinds.contains(occupant.kind),
                  rank(workout.kind, first: first.kind) < rank(occupant.kind, first: first.kind) else { continue }
            if let found = fit(on: day, reason: workout.kind == .long ? .longFirst : first.reason) { return found }
        }
        return nil
    }

    private static func rank(_ kind: TrainerDayKind, first: TrainerDayKind) -> Int {
        kind == .long ? 0 : kind == first ? 1 : 2
    }

    private static func preferredQuality(
        _ plan: TrainerPlan, history: TrainerHistory, week: Day, today: Day
    ) -> (kind: TrainerDayKind, reason: TrainerMissedReason) {
        let previous = week.adding(days: -C.daysPerWeek)
        let planned = weekWorkouts(plan, week: previous)
        let removed = removedWorkouts(original: plan.weekOriginals[previous] ?? [], current: planned)
        let repeated = C.qualityKinds.filter { kind in
            removed.contains { $0.kind == kind }
                || planned.contains { $0.kind == kind && status(of: $0, history: history, today: today, plan: plan).status == .missed }
        }
        if repeated.count == 1, let kind = repeated.first { return (kind, .repeatedMiss) }
        let meters = plan.target.distanceMeters
        let kind: TrainerDayKind = (meters ?? C.missedThresholdRaceMeters) >= C.missedThresholdRaceMeters ? .threshold : .vo2max
        return (kind, .race(meters: meters))
    }

    static func keepsHardDaysApart(
        _ plan: TrainerPlan, draft: TrainerReorderDraft, around day: Day, history: TrainerHistory, today: Day
    ) -> Bool {
        [day.adding(days: -1), day.adding(days: 1)].allSatisfy { neighbor in
            if draft.days.contains(neighbor) {
                return !C.reorderHardKinds.contains(draft.workout(on: neighbor)?.kind ?? .off)
            }
            if let choice = draft.doneChoices[neighbor], C.reorderHardKinds.contains(doneWorkout(choice, on: neighbor, draft: draft)?.kind ?? .off) { return false }
            if history.runs.contains(where: { $0.day == neighbor && C.missedHardRunKinds.contains($0.kind) }) { return false }
            guard draft.doneChoices[neighbor] == nil, let planned = plan.workouts.first(where: { $0.day == neighbor }), C.reorderHardKinds.contains(planned.kind) else { return true }
            return status(of: planned, history: history, today: today, plan: plan).run == nil && neighbor < today
        }
    }
}
