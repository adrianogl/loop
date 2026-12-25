import Foundation
import Insights
import LoopCore

extension TrainerModel {
    func changeableDays() -> [Day] {
        guard let plan else { return [] }
        let week = currentDay.isoWeekStart
        return plan.workouts
            .filter { $0.day.isoWeekStart == week && $0.kind != .off && $0.kind != .race && isVisible($0.day) && !doneDays.contains($0.day) }
            .map(\.day)
            .filter { !dayChangeTargets(from: $0).isEmpty }
            .sorted()
    }

    func missedDays() -> Set<Day> {
        Set((plan.flatMap { reorderDraft($0, original: nil) }?.missed ?? []).compactMap { source in
            if case .planned(let day) = source { day } else { nil }
        })
    }

    func dayChangeTargets(from origin: Day) -> [TrainerDayChangeTarget] {
        guard let plan, !doneDays.contains(origin) else { return [] }
        let candidates = origin >= currentDay && adjustableDays().contains(origin) ? swapCandidates(for: origin) : []
        let moves = Set(moveTargets(from: origin).filter(\.available).map(\.day))
        let undo = undoableMove(on: origin)
        let restore = restorableLong(week: origin)
        let postpone = postponableLong(on: origin)
        let missed = origin < currentDay ? reorderDraft(plan, original: nil) : nil
        return plan.workouts
            .filter { $0.day.isoWeekStart == origin.isoWeekStart && $0.day != origin }
            .sorted { $0.day < $1.day }
            .compactMap { workout in
                let day = workout.day
                let kind: TrainerDayChangeKind
                if let undo, Set([undo.from, undo.to]) == Set([origin, day]) {
                    kind = .undoMove(undo)
                } else if let restore, restore.to == origin, restore.from == day {
                    kind = .restoreLong
                } else if postpone?.to == day {
                    kind = .postponeLong
                } else if moves.contains(day) {
                    kind = .move
                } else if candidates.contains(day) {
                    kind = .swap
                } else if let missed, missed.missed.contains(.planned(origin)), missed.days.contains(day),
                          missed.workouts[.planned(origin)]?.isSameWorkout(as: workout) != true {
                    kind = .placeMissed
                } else {
                    return nil
                }
                return TrainerDayChangeTarget(
                    day: day, kind: kind,
                    label: TrainerAdjustText.changeTarget(day, occupant: workout, isPastOrigin: origin < currentDay, goesBack: kind.goesBack)
                )
            }
    }

    func dayChangeProposal(from origin: Day, to target: TrainerDayChangeTarget) -> TrainerAdjustProposal? {
        switch target.kind {
        case .undoMove(let move): undoMoveProposal(move)
        case .restoreLong, .postponeLong: longPostponeProposal(week: origin.isoWeekStart)
        case .move: moveProposal(from: origin, to: target.day)
        case .swap: swapProposal(TrainerChatSwap(first: origin, second: target.day))
        case .placeMissed: placeMissedProposal(from: origin, to: target.day)
        }
    }

    private func placeMissedProposal(from origin: Day, to day: Day) -> TrainerAdjustProposal? {
        guard let plan, var draft = reorderDraft(plan, original: nil), let workout = draft.workouts[.planned(origin)] else { return nil }
        let occupant = draft.workout(on: day)
        draft.place(.planned(origin), on: day)
        let after = TrainerEngine.reorderWeek(plan, draft: draft, now: .now)
        guard after != plan else { return nil }
        let warning = reorderWarnings(draft).first { $0.first == day || $0.second == day }
        let base = TrainerAdjustRouter.proposal(
            action: .placeMissed(draft), before: plan, after: after, today: currentDay, fallback: "",
            warning: warning.map { TrainerSwapWarning(title: $0.title, text: $0.text) }, rowsFrom: origin
        )
        return TrainerAdjustProposal(
            action: base.action, summary: TrainerAdjustText.placeMissedSummary(workout, to: day, replacing: occupant), scope: base.scope,
            rows: base.rows, hiddenRows: base.hiddenRows, warning: base.warning
        )
    }
}
