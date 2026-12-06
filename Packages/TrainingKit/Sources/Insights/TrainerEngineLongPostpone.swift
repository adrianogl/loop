import Foundation
import TrainingCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func longPostpone(_ plan: TrainerPlan, week: Day) -> TrainerLongPostpone? {
        guard let from = plan.postponedLongs.first(where: { $0.isoWeekStart == week.isoWeekStart }) else { return nil }
        let postpone = TrainerLongPostpone(from: from, to: from.adding(days: 1))
        guard plan.workouts.contains(where: { $0.day == postpone.to && $0.kind == .long }) else { return nil }
        return postpone
    }

    public static func postponableLong(_ plan: TrainerPlan, week: Day, today: Day, doneDays: Set<Day>) -> TrainerLongPostpone? {
        guard longPostpone(plan, week: week) == nil,
              let long = plan.workouts.first(where: { $0.day.isoWeekStart == week.isoWeekStart && $0.kind == .long }),
              long.day.isoWeekday - 1 == C.postponableLongOffset,
              long.day >= today, !doneDays.contains(long.day) else { return nil }
        let next = long.day.adding(days: 1)
        guard next.isoWeekStart == long.day.isoWeekStart, !doneDays.contains(next), move(plan, involving: next) == nil,
              let target = plan.workouts.first(where: { $0.day == next }), target.kind != .race else { return nil }
        return TrainerLongPostpone(from: long.day, to: next)
    }

    public static func restorableLong(_ plan: TrainerPlan, week: Day, today: Day, doneDays: Set<Day>) -> TrainerLongPostpone? {
        guard let postpone = longPostpone(plan, week: week), postpone.from >= today, !doneDays.contains(postpone.to),
              move(plan, involving: postpone.from) == nil,
              plan.workouts.contains(where: { $0.day == postpone.from }) else { return nil }
        return postpone
    }

    public static func postponeLong(_ plan: TrainerPlan, _ postpone: TrainerLongPostpone, now: Date) -> TrainerPlan {
        var result = swapWorkouts(plan, postpone.from, postpone.to, now: now)
        guard result != plan else { return plan }
        result.postponedLongs.removeAll { $0.isoWeekStart == postpone.from.isoWeekStart }
        result.postponedLongs.append(postpone.from)
        result.versions[result.versions.count - 1].summary = T.postponedLongSummary(postpone)
        return result
    }

    public static func restoreLong(_ plan: TrainerPlan, _ postpone: TrainerLongPostpone, now: Date) -> TrainerPlan {
        var result = swapWorkouts(plan, postpone.from, postpone.to, now: now)
        guard result != plan else { return plan }
        result.postponedLongs.removeAll { $0 == postpone.from }
        result.versions[result.versions.count - 1].summary = T.restoredLongSummary(postpone)
        return result
    }

    public static func postponeWarning(plan: TrainerPlan, postpone: TrainerLongPostpone, candidates: [Day]) -> TrainerSwapWarning? {
        if let warning = swapWarning(plan: plan, day: postpone.from, other: postpone.to, candidates: candidates) { return warning }
        guard let long = plan.workouts.first(where: { $0.day == postpone.from && $0.kind == .long }),
              let quality = plan.workouts.first(where: { $0.day == postpone.to.adding(days: 1) }),
              C.qualityKinds.contains(quality.kind) else { return nil }
        var moved = long
        moved.day = postpone.to
        return T.postponedLongBeforeQuality(long: moved, quality: quality)
    }
}
