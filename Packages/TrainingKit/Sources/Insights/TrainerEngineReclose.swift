import Foundation
import TrainingCore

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
              plan.versions[(closure + 1)...].allSatisfy({ keepsClosingState($0.trigger, week: index) }) else { return nil }
        let lastDay = week.start.adding(days: C.daysPerWeek * 2 - 1)
        guard week.start <= today, today <= lastDay else { return nil }
        return week
    }

    private static func keepsClosingState(_ trigger: TrainerTrigger, week index: Int) -> Bool {
        switch trigger {
        case .weekRevisited(let revisited): revisited == index
        case .strengthChanged: true
        default: false
        }
    }

    public static func reclose(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date, keeping: Set<Day> = []) -> TrainerPlan? {
        guard let week = reclosableWeek(plan, today: today) else { return nil }
        let closure = plan.versions.last { $0.trigger == .weekEnded(week.index) }
        let next = week.start.adding(days: C.daysPerWeek)
        var restored = plan
        if let state = closure?.closing {
            state.apply(to: &restored)
            let days = Set((0..<C.daysPerWeek).map { week.start.adding(days: $0) })
            let weekRuns = Set(history.runs.filter { days.contains($0.day) }.map(\.activityId))
            restored.processedActivityIds.removeAll { weekRuns.contains($0) }
        } else {
            restored.heldLongs = restored.heldLongs.filter { $0.key < next }
            restored.earlyLightWeeks[next] = nil
            restored.calmWeeks.removeAll { $0 == next }
        }
        var result = adjust(restored, history: history, today: today, now: now, trigger: .weekEnded(week.index))
        guard result.versions.count > plan.versions.count, let last = result.versions.indices.last else { return nil }
        result.versions[last].summary = [T.weekReclosed(week.index), result.versions[last].summary].joined(separator: " ")
        for day in keeping {
            result.workouts.removeAll { $0.day == day }
            if var kept = plan.workouts.first(where: { $0.day == day }) {
                kept.edited = true
                result.workouts.append(kept)
            }
            result.versions[last].changes.removeAll { $0.day == day }
        }
        result.workouts.sort { $0.day < $1.day }
        return result
    }
}
