import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func reclosableWeek(_ plan: TrainerPlan, today: Day) -> TrainerWeek? {
        guard plan.endedOn == nil else { return nil }
        let closed = plan.versions.compactMap { version -> Int? in
            if case .weekEnded(let index) = version.trigger { return index }
            return nil
        }
        guard let index = closed.max(), let week = plan.weeks.first(where: { $0.index == index }),
              let closure = plan.versions.lastIndex(where: { $0.trigger == .weekEnded(index) }),
              plan.versions[(closure + 1)...].allSatisfy({ keepsClosingState($0.trigger, week: week) }) else { return nil }
        let lastDay = week.start.adding(days: C.daysPerWeek * 2 - 1)
        guard week.start <= today, today <= lastDay else { return nil }
        return week
    }

    public static func hasRunsAfterClosing(_ plan: TrainerPlan, week: TrainerWeek, history: TrainerHistory) -> Bool {
        guard let closure = plan.versions.last(where: { $0.trigger == .weekEnded(week.index) }) else { return false }
        let end = week.start.adding(days: C.daysPerWeek)
        let runs = history.runs.filter { $0.day >= week.start && $0.day < end }
        if let closed = closure.closing?.runs { return runs.contains { !closed.contains($0.activityId) } }
        let closedOn = Day.today(now: closure.createdAt)
        return runs.contains { $0.day > closedOn }
    }

    private static func keepsClosingState(_ trigger: TrainerTrigger, week: TrainerWeek) -> Bool {
        switch trigger {
        case .weekRevisited(let revisited): revisited == week.index
        case .strengthChanged: true
        case .lightWeek(let day): day > week.start.adding(days: C.daysPerWeek)
        case .edited(let edit): !edit.days.isEmpty && edit == TrainerEdit(days: edit.days) && edit.days.allSatisfy { $0.isoWeekStart == week.start }
        default: isRulesRefresh(trigger)
        }
    }

    public static func reclose(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date, keeping: Set<Day> = []) -> TrainerPlan? {
        guard let week = reclosableWeek(plan, today: today) else { return nil }
        let closure = plan.versions.last { $0.trigger == .weekEnded(week.index) }
        let next = week.start.adding(days: C.daysPerWeek)
        let days = Set((0..<C.daysPerWeek).map { week.start.adding(days: $0) })
        var restored = plan
        if let state = closure?.closing {
            state.apply(to: &restored)
            let weekRuns = Set(history.runs.filter { days.contains($0.day) }.map(\.activityId))
            restored.processedActivityIds.removeAll { weekRuns.contains($0) }
        } else {
            restored.heldLongs = restored.heldLongs.filter { $0.key < next }
            restored.cappedLongs = restored.cappedLongs.filter { $0.key < next }
            restored.earlyLightWeeks[next] = nil
            restored.calmWeeks.removeAll { $0 == next }
            let weekEnd = week.start.adding(days: C.daysPerWeek - 1)
            let longs = plan.workouts.filter { $0.kind == .long && days.contains($0.day) }
            let longRuns = Set(longs.compactMap { matchedRun(for: $0, plan: plan, history: history, today: weekEnd)?.activityId })
                .union(history.runs.filter { run in longs.contains { $0.day == run.day } }.map(\.activityId))
            let otherRuns = Set(history.runs.filter { days.contains($0.day) && !longRuns.contains($0.activityId) }.map(\.activityId))
            restored.processedActivityIds.removeAll { otherRuns.contains($0) }
        }
        var result = adjust(restored, history: history, today: today, now: now, trigger: .weekEnded(week.index), endsByHand: closure?.closing?.endedByHand == true)
        guard result.versions.count > plan.versions.count, let last = result.versions.indices.last else { return nil }
        result.versions[last].summary = [T.weekReclosed(week), result.versions[last].summary].joined(separator: " ")
        let holdDropped = plan.heldLongs.keys.contains { $0 >= next } && !result.heldLongs.keys.contains { $0 >= next }
        let long = plan.workouts.first { $0.kind == .long && days.contains($0.day) }
        for index in result.versions[last].changes.indices where result.versions[last].changes[index].reason == T.skeletonFallback {
            let change = result.versions[last].changes[index]
            let kind = change.day.flatMap { day in result.workouts.first { $0.day == day }?.kind }
            if let kind, kind == .threshold || kind == .vo2max, let text = qualityOnTarget(kind, days: days, plan: plan, history: history, today: today) {
                result.versions[last].changes[index].reason = text
            } else if holdDropped, let long {
                result.versions[last].changes[index].reason = T.recloseHoldDropped(long.day)
            }
        }
        for day in keeping {
            result.workouts.removeAll { $0.day == day }
            if var kept = plan.workouts.first(where: { $0.day == day }) {
                kept.edited = true
                result.workouts.append(kept)
            }
            result.versions[last].changes.removeAll { $0.day == day }
        }
        result.workouts.sort { $0.day < $1.day }
        let keptWeeks = Set(keeping.map(\.isoWeekStart))
        let recounted = withPlannedMeters(
            result.weeks, workouts: result.workouts, structure: result.structure, target: result.target, history: history, today: today,
            paces: result.paces
        )
        result.weeks = zip(result.weeks, recounted).map { keptWeeks.contains($0.start) ? $1 : $0 }
        return result
    }

    private static func qualityOnTarget(_ kind: TrainerDayKind, days: Set<Day>, plan: TrainerPlan, history: TrainerHistory, today: Day) -> String? {
        guard let workout = plan.workouts.filter({ $0.kind == kind && days.contains($0.day) }).max(by: { $0.day < $1.day }) else { return nil }
        let outcome = status(of: workout, history: history, today: today, plan: plan)
        let missed = [T.qualityMissPrefix(workout.name, day: workout.day), T.savedQualityMissPrefix(kind, day: workout.day)]
        guard plan.versions.contains(where: { $0.changes.contains { change in missed.contains { change.reason.hasPrefix($0) } } }),
              outcome.status == .done, let run = outcome.run, let on = run.activeOnTarget, let total = run.activeTotal else { return nil }
        return T.recloseQualityOnTarget(workout.name, day: workout.day, onTarget: on, total: total)
    }
}
