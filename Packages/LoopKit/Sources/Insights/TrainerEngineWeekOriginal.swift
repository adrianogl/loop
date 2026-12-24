import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func weekOriginals(_ plan: TrainerPlan, after workouts: [TrainerWorkout], trigger: TrainerTrigger) -> [Day: [TrainerWorkout]] {
        let before = Dictionary(grouping: plan.workouts, by: \.day.isoWeekStart)
        let after = Dictionary(grouping: workouts, by: \.day.isoWeekStart)
        var result = plan.weekOriginals
        for (week, old) in before {
            let previous = byDay(old)
            let next = byDay(after[week] ?? [])
            guard previous != next else { continue }
            if isUserWeekEdit(trigger) {
                if result[week] == nil, !previous.contains(where: \.edited) { result[week] = previous }
            } else {
                result[week] = result[week].flatMap { followingTrainer($0, from: previous, to: next, trigger: trigger) }
            }
            if result[week] == next { result[week] = nil }
        }
        let kept = Set(result.keys.sorted().suffix(C.weekOriginalsKept))
        return result.filter { kept.contains($0.key) }
    }

    private static func isUserWeekEdit(_ trigger: TrainerTrigger) -> Bool {
        guard case .edited(let edit) = trigger else { return false }
        return edit == TrainerEdit(days: edit.days)
    }

    private static func followingTrainer(
        _ original: [TrainerWorkout], from previous: [TrainerWorkout], to next: [TrainerWorkout], trigger: TrainerTrigger
    ) -> [TrainerWorkout]? {
        switch trigger {
        case .request, .edited, .created, .lightWeek: return nil
        default: break
        }
        var result = original
        for workout in next where !previous.contains(workout) {
            guard !workout.edited, let index = result.firstIndex(where: { $0.day == workout.day }),
                  result[index].kind == workout.kind else { return nil }
            result[index] = workout
        }
        return result
    }

    public static func weekOriginal(_ plan: TrainerPlan, week day: Day, history: TrainerHistory, today: Day) -> [TrainerWorkout]? {
        let week = day.isoWeekStart
        if let saved = plan.weekOriginals[week] { return saved }
        let current = weekWorkouts(plan, week: week)
        guard current.contains(where: \.edited) else { return nil }
        var long = plan.longPlan
        if long.mode == .blocks { long.evidence = longEvidence(history: history, plan: plan, today: today) }
        let generated = detailWorkouts(
            weeks: plan.weeks, structure: plan.structure, paces: plan.paces, history: history, target: plan.target, today: week,
            past: plan.workouts.filter { $0.day < week }, requests: activeRequests(of: plan, today: today),
            peakVolume: chosenVolumes(plan, history: history, today: today).peak, long: long, plan: plan
        )
        return current.map { workout in
            workout.edited ? generated.first { $0.day == workout.day } ?? workout : workout
        }
    }

    public static func restoringOriginal(_ draft: TrainerReorderDraft, plan: TrainerPlan, doneDays: Set<Day>) -> TrainerReorderDraft {
        let current = weekWorkouts(plan, week: draft.week)
        let original = draft.original ?? current
        let done = current.filter { workout in
            doneDays.contains(workout.day)
                || workout.day < draft.today && C.missedStrongKinds.contains(workout.kind) && !draft.missed.contains(.planned(workout.day))
        }
        let open = removedWorkouts(original: original, current: done)
        var result = draft
        result.workouts = Dictionary(uniqueKeysWithValues: open.map { (.original($0.day), $0) })
        result.slots = [:]
        result.tray = []
        result.missed = []
        result.restoredPast = [:]
        for workout in open {
            let source = TrainerReorderSource.original(workout.day)
            if draft.days.contains(workout.day) {
                result.slots[workout.day] = source
            } else if doneDays.contains(workout.day) {
                result.tray.append(source)
            } else if workout.day < draft.today, C.reorderMissedKinds.contains(workout.kind) {
                result.tray.append(source)
                result.missed.insert(source)
            }
        }
        for workout in original where workout.day < draft.today && !doneDays.contains(workout.day) && !done.contains(where: { $0.day == workout.day }) {
            let stays = workout.kind == .off || workout.kind == .race || open.contains(workout)
            result.restoredPast[workout.day] = stays ? workout : reorderOff(workout.day)
        }
        for index in result.strength.indices where draft.strengthDays.contains(result.strength[index].origin) {
            result.strength[index].day = result.strength[index].origin
        }
        return result
    }

    public static func canRestoreOriginal(_ draft: TrainerReorderDraft, plan: TrainerPlan, doneDays: Set<Day>) -> Bool {
        let restored = restoringOriginal(draft, plan: plan, doneDays: doneDays)
        return reorderedWeek(plan, draft: restored) != weekWorkouts(plan, week: draft.week) || restored.strength != draft.strength
    }

    static func weekWorkouts(_ plan: TrainerPlan, week: Day) -> [TrainerWorkout] {
        byDay(plan.workouts.filter { $0.day.isoWeekStart == week })
    }

    private static func byDay(_ workouts: [TrainerWorkout]) -> [TrainerWorkout] {
        workouts.sorted { $0.day < $1.day }
    }
}
