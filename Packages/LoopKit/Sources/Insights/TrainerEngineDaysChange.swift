import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func changeDays(
        _ plan: TrainerPlan, preference: TrainerDayPreference, structure: [Int: TrainerDayKind], history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        let edit = TrainerEdit(
            structure: structure != plan.structure ? structure : nil, dayPreference: preference != plan.dayPreference ? preference : nil
        )
        guard edit.structure != nil || edit.dayPreference != nil else { return plan }
        let edited = applyEdit(plan, edit: edit, history: history, today: today, now: now)
        guard edited.versions.count > plan.versions.count else { return plan }
        let currentWeek = today.isoWeekStart
        let nextWeek = currentWeek.adding(days: C.daysPerWeek)
        let currentIndex = plan.weeks.first { $0.start == currentWeek }?.index
        var result = edited
        result.workouts = plan.workouts.filter { $0.day < nextWeek } + edited.workouts.filter { $0.day >= nextWeek }
        result.weeks = edited.weeks.map { week in
            week.start < nextWeek ? plan.weeks.first { $0.start == week.start } ?? week : week
        }
        result.weekOriginals = edited.weekOriginals.filter { $0.key >= nextWeek }
            .merging(plan.weekOriginals.filter { $0.key < nextWeek }) { _, kept in kept }
        result.weekOriginals[currentWeek] = weekOriginal(plan, week: currentWeek, history: history, today: today)
        var version = result.versions.removeLast()
        version.changes = version.changes.filter { change in
            if let day = change.day { return day >= nextWeek }
            return currentIndex == nil || change.weekIndex != currentIndex
        }
        result.versions.append(version)
        return result
    }
}
