import Foundation
import TrainingCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func activeMoves(_ plan: TrainerPlan) -> [TrainerWorkoutMove] {
        plan.movedWorkouts.filter { move in
            plan.workouts.contains { $0.day == move.to && $0.kind == move.kind && $0.edited }
                && plan.workouts.contains { $0.day == move.from && C.moveTargetKinds.contains($0.kind) }
        }
    }

    public static func move(_ plan: TrainerPlan, involving day: Day) -> TrainerWorkoutMove? {
        activeMoves(plan).first { $0.from == day || $0.to == day }
    }

    public static func movableWorkout(_ plan: TrainerPlan, day: Day, today: Day, doneDays: Set<Day>) -> TrainerWorkout? {
        guard day.weekStart == today.weekStart, !doneDays.contains(day), move(plan, involving: day) == nil,
              longPostpone(plan, week: day)?.to != day,
              let workout = plan.workouts.first(where: { $0.day == day }),
              C.movableKinds.contains(workout.kind),
              day.adding(days: 1).weekStart == day.weekStart else { return nil }
        return workout
    }

    public static func moveTargets(_ plan: TrainerPlan, from day: Day, today: Day, doneDays: Set<Day>) -> [TrainerMoveTarget] {
        guard movableWorkout(plan, day: day, today: today, doneDays: doneDays) != nil else { return [] }
        let first = max(today, day.adding(days: 1))
        let blocked = Set(activeMoves(plan).flatMap { [$0.from, $0.to] })
        let postponed = longPostpone(plan, week: day)
        return plan.workouts
            .filter { $0.day >= first && $0.day.weekStart == day.weekStart }
            .sorted { $0.day < $1.day }
            .map { workout in
                let available = C.moveTargetKinds.contains(workout.kind) && !doneDays.contains(workout.day)
                    && !blocked.contains(workout.day) && postponed?.from != workout.day
                return TrainerMoveTarget(day: workout.day, kind: workout.kind, title: workout.title, available: available)
            }
    }

    public static func moveWorkout(_ plan: TrainerPlan, from: Day, to: Day, now: Date) -> TrainerPlan {
        guard let workout = plan.workouts.first(where: { $0.day == from }) else { return plan }
        var result = swapWorkouts(plan, from, to, now: now)
        guard result != plan else { return plan }
        let move = TrainerWorkoutMove(from: from, to: to, kind: workout.kind)
        result.movedWorkouts.removeAll { $0.from == from || $0.to == to || $0.from == to || $0.to == from }
        result.movedWorkouts.append(move)
        result.versions[result.versions.count - 1].summary = T.movedWorkoutSummary(move, title: workout.title)
        return result
    }

    public static func undoMove(_ plan: TrainerPlan, _ move: TrainerWorkoutMove, now: Date) -> TrainerPlan {
        guard let workout = plan.workouts.first(where: { $0.day == move.to }) else { return plan }
        var result = swapWorkouts(plan, move.to, move.from, now: now)
        guard result != plan else { return plan }
        result.movedWorkouts.removeAll { $0 == move }
        result.versions[result.versions.count - 1].summary = T.undoneMoveSummary(move, title: workout.title)
        return result
    }

    public static func undoableMove(_ plan: TrainerPlan, day: Day, doneDays: Set<Day>) -> TrainerWorkoutMove? {
        guard let move = move(plan, involving: day), !doneDays.contains(move.to), !doneDays.contains(move.from) else { return nil }
        return move
    }

    public static func moveWarning(_ plan: TrainerPlan, from: Day, to: Day, candidates: [Day]) -> TrainerSwapWarning? {
        if let warning = swapWarning(plan: plan, day: from, other: to, candidates: candidates) { return warning }
        guard var moved = plan.workouts.first(where: { $0.day == from }), C.qualityKinds.contains(moved.kind),
              let long = plan.workouts.first(where: { $0.day == to.adding(days: -1) && $0.kind == .long }) else { return nil }
        moved.day = to
        return T.movedQualityAfterLong(moved: moved, long: long)
    }
}
