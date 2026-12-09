import Foundation
import Insights
import TrainingCore

extension TrainerModel {
    func reorderDraft() -> TrainerReorderDraft? {
        plan.flatMap {
            TrainerEngine.reorderDraft(
                $0, strength: strengthPlan, today: currentDay, doneDays: doneDays, strengthDoneDays: history.strengthDoneDays
            )
        }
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
