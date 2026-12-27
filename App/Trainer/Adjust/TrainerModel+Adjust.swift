import Foundation
import Insights
import LoopCore

extension TrainerModel {
    func adjustableDays() -> [Day] {
        guard let plan else { return [] }
        let today = currentDay
        return plan.workouts
            .filter { $0.day >= today && today.days(until: $0.day) < TrainerAdjustConstants.dayWindow && TrainerEngine.isEditable($0) && isVisible($0.day) }
            .filter { workout in !history.runs.contains { $0.day == workout.day } }
            .map(\.day)
            .sorted()
    }

    func adjustDayCells() -> [TrainerAdjustDayCell] {
        TrainerAdjustRouter.dayCells(
            workouts: plan?.workouts ?? [], adjustable: adjustableDays(), changeable: Set(changeableDays()), missed: missedDays(), done: doneDays,
            today: currentDay, isVisible: isVisible
        )
    }

    func requestProposal(_ request: TrainerRequest) async -> TrainerAdjustProposal? {
        guard let preview = await previewAdjust(.request(request)) else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .request(request), before: preview.before, after: preview.after, today: currentDay,
            fallback: TrainerText.categoryTitle(request.category), isVisible: isVisible
        )
    }

    func lightWeekProposal(_ start: Day) async -> TrainerAdjustProposal? {
        guard let preview = await previewAdjust(.lightWeek(start)), preview.after != preview.before else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .lightWeek(start), before: preview.before, after: preview.after, today: currentDay,
            fallback: TrainerAdjustText.chip(.lighterWeek), isVisible: isVisible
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

    var doneDays: Set<Day> {
        Set(history.runs.map(\.day))
    }

    func postponableLong(on day: Day) -> TrainerLongPostpone? {
        guard let plan, let postpone = TrainerEngine.postponableLong(plan, week: day, today: currentDay, doneDays: doneDays),
              postpone.from == day else { return nil }
        return postpone
    }

    func restorableLong(week: Day) -> TrainerLongPostpone? {
        plan.flatMap { TrainerEngine.restorableLong($0, week: week, today: currentDay, doneDays: doneDays) }
    }

    func longPostponeProposal(week: Day) -> TrainerAdjustProposal? {
        guard let plan else { return nil }
        if let postpone = restorableLong(week: week) {
            let after = TrainerEngine.restoreLong(plan, postpone, now: .now)
            guard after != plan else { return nil }
            let base = TrainerAdjustRouter.proposal(
                action: .restoreLong(postpone), before: plan, after: after, today: currentDay, fallback: TrainerAdjustText.restoreSummary(postpone)
            )
            return TrainerAdjustProposal(
                action: base.action, summary: TrainerAdjustText.restoreSummary(postpone), scope: base.scope, rows: base.rows,
                hiddenRows: base.hiddenRows, warning: nil
            )
        }
        guard let postpone = TrainerEngine.postponableLong(plan, week: week, today: currentDay, doneDays: doneDays) else { return nil }
        let after = TrainerEngine.postponeLong(plan, postpone, now: .now)
        guard after != plan else { return nil }
        let freed = plan.workouts.first { $0.day == postpone.to }?.kind == .off
        let strength = !(row(for: postpone.from.iso)?.strength.isEmpty ?? true)
        let summary = TrainerAdjustText.postponeSummary(postpone, freesDay: freed, keepsStrength: strength)
        let base = TrainerAdjustRouter.proposal(
            action: .postponeLong(postpone), before: plan, after: after, today: currentDay, fallback: summary,
            warning: TrainerEngine.postponeWarning(plan: plan, postpone: postpone, candidates: swapCandidates(for: postpone.from))
        )
        let nextIndex = plan.weeks.first { $0.start == postpone.from.isoWeekStart.adding(days: TrainerAdjustConstants.daysPerWeek) }?.number
        return TrainerAdjustProposal(
            action: base.action, summary: summary, scope: base.scope, rows: base.rows, hiddenRows: base.hiddenRows, warning: base.warning,
            note: TrainerAdjustRouter.postponeNote(postpone, nextIndex: nextIndex, published: WeeklyPublishStore(defaults: defaults).publishedWeek())
        )
    }

    func apply(_ proposal: TrainerAdjustProposal, keeping: Set<Day> = []) async {
        switch proposal.action {
        case .request(let request): await self.request(request)
        case .lightWeek(let start): await toggleLightWeek(start)
        case .swap(let swap): saveWorkoutEdit(day: swap.first, edited: nil, swapWith: swap.second, kind: .adjustPlan)
        case .postponeLong(let postpone): saveLongPostpone(postpone, restore: false)
        case .restoreLong(let postpone): saveLongPostpone(postpone, restore: true)
        case .moveWorkout(let from, let to): saveMove(from: from, to: to)
        case .undoMove(let move): saveUndoMove(move)
        case .placeMissed(let draft): savePlacedMissed(draft)
        case .reclose: await saveReclose(keeping: keeping)
        case .endWeek(let week): await saveEndWeek(week)
        }
    }
}
