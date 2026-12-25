import Foundation
import Insights
import LoopCore

extension TrainerModel {
    func reorderDraft(allowsNoDays: Bool = false) -> TrainerReorderDraft? {
        plan.flatMap {
            reorderDraft($0, original: TrainerEngine.weekOriginal($0, week: currentDay, history: history, today: currentDay), allowsNoDays: allowsNoDays)
        }
    }

    func reorderDraft(_ plan: TrainerPlan, original: [TrainerWorkout]?, allowsNoDays: Bool = false) -> TrainerReorderDraft? {
        let week = currentDay.isoWeekStart
        let elsewhere = plan.workouts.filter { workout in
            workout.day.isoWeekStart == week && workout.day < currentDay && !doneDays.contains(workout.day)
                && TrainerEngine.matchedRun(for: workout, plan: plan, history: history, today: currentDay) != nil
        }
        return TrainerEngine.reorderDraft(
            plan, strength: strengthPlan, today: currentDay, doneDays: doneDays, strengthDoneDays: history.strengthDoneDays,
            doneElsewhere: Set(elsewhere.map(\.day)), original: original, allowsNoDays: allowsNoDays
        )
    }

    func restoredReorder(_ initial: TrainerReorderDraft) -> TrainerReorderDraft? {
        guard let plan, TrainerEngine.canRestoreOriginal(initial, plan: plan, doneDays: doneDays) else { return nil }
        return TrainerEngine.restoringOriginal(initial, plan: plan, doneDays: doneDays)
    }

    var missedSuggestion: TrainerMissedSuggestion? {
        guard isLoaded, historyReady(), hasActivePlan, let plan, let draft = reorderDraft(plan, original: nil),
              let suggestion = TrainerEngine.missedSuggestion(plan, draft: draft, history: history, today: currentDay),
              suggestion.missed.contains(where: { !keptMissedDays.contains($0.day) }) else { return nil }
        return suggestion
    }

    func keepMissed(_ suggestion: TrainerMissedSuggestion) {
        keepMissedDays(suggestion.missed.map(\.day))
    }

    func missedWorkoutDays(in draft: TrainerReorderDraft) -> [Day] {
        draft.missed.map(\.day)
    }

    func reorderWarnings(_ draft: TrainerReorderDraft) -> [TrainerReorderWarning] {
        plan.map { TrainerEngine.reorderWarnings($0, draft: draft) } ?? []
    }

    func reorderRows(_ draft: TrainerReorderDraft) -> [TrainerAdjustRow] {
        guard let plan else { return [] }
        let after = TrainerEngine.reorderWeek(plan, draft: draft, now: .now)
        return TrainerAdjustRouter.rows(before: plan.workouts, after: after.workouts, from: draft.week)
    }

    func reorderStrengthRows(_ draft: TrainerReorderDraft, initial: TrainerReorderDraft) -> [TrainerReorderStrengthRow] {
        draft.strength.compactMap { item in
            guard let before = initial.strength.first(where: { $0.id == item.id }), before.day != item.day else { return nil }
            return TrainerReorderStrengthRow(id: item.id, name: item.session.name, before: before.day, after: item.day)
        }
    }
}
