import Foundation
import Insights
import TrainingCore

extension TrainerModel {
    func adjustableDays() -> [Day] {
        guard let plan else { return [] }
        let today = currentDay
        return plan.workouts
            .filter { $0.day >= today && today.days(until: $0.day) < TrainerAdjustConstants.dayWindow && TrainerEngine.isEditable($0) }
            .filter { workout in !history.runs.contains { $0.day == workout.day } }
            .map(\.day)
            .sorted()
    }

    func requestProposal(_ request: TrainerRequest) async -> TrainerAdjustProposal? {
        guard let preview = await previewAdjust(.request(request)) else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .request(request), before: preview.before, after: preview.after, today: currentDay,
            fallback: TrainerText.categoryTitle(request.category)
        )
    }

    func lightWeekProposal(_ start: Day) async -> TrainerAdjustProposal? {
        guard let preview = await previewAdjust(.lightWeek(start)), preview.after != preview.before else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .lightWeek(start), before: preview.before, after: preview.after, today: currentDay,
            fallback: TrainerAdjustText.chip(.lighterWeek)
        )
    }

    func swapProposal(_ swap: TrainerChatSwap) -> TrainerAdjustProposal? {
        guard let plan else { return nil }
        let candidates = swapCandidates(for: swap.first)
        guard candidates.contains(swap.second) else { return nil }
        let after = TrainerEngine.swapWorkouts(plan, swap.first, swap.second, now: .now)
        guard after != plan else { return nil }
        let warning = TrainerEngine.swapWarning(plan: plan, day: swap.first, other: swap.second, candidates: candidates)
        return TrainerAdjustRouter.proposal(
            action: .swap(swap), before: plan, after: after, today: currentDay,
            fallback: TrainerChatActions.label(for: swap), warning: warning
        )
    }

    func apply(_ proposal: TrainerAdjustProposal) async {
        switch proposal.action {
        case .request(let request): await self.request(request)
        case .lightWeek(let start): await toggleLightWeek(start)
        case .swap(let swap): saveWorkoutEdit(day: swap.first, edited: nil, swapWith: swap.second)
        }
    }
}
