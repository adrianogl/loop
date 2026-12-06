import Foundation
import Insights
import TrainingCore

extension TrainerModel {
    func movableWorkout(on day: Day) -> TrainerWorkout? {
        plan.flatMap { TrainerEngine.movableWorkout($0, day: day, today: currentDay, doneDays: doneDays) }
    }

    func moveTargets(from day: Day) -> [TrainerMoveTarget] {
        plan.map { TrainerEngine.moveTargets($0, from: day, today: currentDay, doneDays: doneDays) } ?? []
    }

    func undoableMove(on day: Day) -> TrainerWorkoutMove? {
        plan.flatMap { TrainerEngine.undoableMove($0, day: day, doneDays: doneDays) }
    }

    func firstMovableDay() -> Day? {
        guard let plan else { return nil }
        let week = currentDay.isoWeekStart
        return plan.workouts.map(\.day).filter { $0.isoWeekStart == week }.sorted().first { movableWorkout(on: $0) != nil }
    }

    func moveProposal(from: Day, to: Day) -> TrainerAdjustProposal? {
        guard let plan, let workout = movableWorkout(on: from),
              let target = moveTargets(from: from).first(where: { $0.day == to && $0.available }) else { return nil }
        let after = TrainerEngine.moveWorkout(plan, from: from, to: to, now: .now)
        guard after != plan else { return nil }
        let strength = !(row(for: from.iso)?.strength.isEmpty ?? true)
        let summary = TrainerAdjustText.moveSummary(workout, to: to, freesDay: target.kind == .off, keepsStrength: strength)
        let candidates = moveTargets(from: from).filter(\.available).map(\.day)
        let base = TrainerAdjustRouter.proposal(
            action: .moveWorkout(from: from, to: to), before: plan, after: after, today: currentDay, fallback: summary,
            warning: TrainerEngine.moveWarning(plan, from: from, to: to, candidates: candidates), rowsFrom: from
        )
        return TrainerAdjustProposal(
            action: base.action, summary: summary, scope: base.scope, rows: base.rows, hiddenRows: base.hiddenRows, warning: base.warning
        )
    }

    func undoMoveProposal(_ move: TrainerWorkoutMove) -> TrainerAdjustProposal? {
        guard let plan else { return nil }
        let after = TrainerEngine.undoMove(plan, move, now: .now)
        guard after != plan else { return nil }
        let summary = TrainerAdjustText.undoMoveSummary(move)
        let base = TrainerAdjustRouter.proposal(
            action: .undoMove(move), before: plan, after: after, today: currentDay, fallback: summary, rowsFrom: move.from
        )
        return TrainerAdjustProposal(
            action: base.action, summary: summary, scope: base.scope, rows: base.rows, hiddenRows: base.hiddenRows, warning: nil
        )
    }
}
