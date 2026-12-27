import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func changeDays(
        _ plan: TrainerPlan, preference: TrainerDayPreference, structure: [Int: TrainerDayKind], longerEasyRuns: Bool? = nil,
        history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        var target = plan.target
        if let longerEasyRuns { target.allowsLongerEasyRuns = longerEasyRuns }
        let edit = TrainerEdit(
            target: target != plan.target ? target : nil, structure: structure != plan.structure ? structure : nil, dayPreference: preference != plan.dayPreference ? preference : nil
        )
        guard edit.target != nil || edit.structure != nil || edit.dayPreference != nil else { return plan }
        return applyEdit(plan, edit: edit, history: history, today: today, now: now)
    }

    static func currentWeekHold(_ plan: TrainerPlan, source: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerWeekHold? {
        let week = today.isoWeekStart
        guard firstPlannedDay(plan, today: today) == today, plan.weeks.contains(where: { $0.start == week }) else { return nil }
        if replacesPlan(plan.target, source.target) {
            let started = history.runs.contains { $0.day >= week && $0.day <= today }
            return started && source.target.date?.isoWeekStart != week ? .goal : nil
        }
        let keepsDays = plan.structure == source.structure && plan.dayPreference == source.dayPreference
            && plan.target.allowsLongerEasyRuns == source.target.allowsLongerEasyRuns
        return keepsDays ? nil : .days
    }

    private static func replacesPlan(_ old: TrainerTarget, _ new: TrainerTarget) -> Bool {
        old.kind != new.kind || old.date != new.date || old.distanceMeters != new.distanceMeters || old.cycle?.focus != new.cycle?.focus
    }

    static func keepingWeek(
        _ plan: TrainerPlan, source: TrainerPlan, edited: TrainerPlan, hold: TrainerWeekHold, edit: TrainerEdit, history: TrainerHistory,
        today: Day, now: Date
    ) -> TrainerPlan {
        let currentWeek = today.isoWeekStart
        let nextWeek = currentWeek.adding(days: C.daysPerWeek)
        let base = hold == .days ? withoutNewDays(plan, source: source, edit: edit, history: history, today: today, now: now) : plan
        var result = edited
        result.workouts = base.workouts.filter { $0.day < nextWeek } + edited.workouts.filter { $0.day >= nextWeek }
        result.weeks = edited.weeks.map { week in
            guard week.start < nextWeek, let kept = base.weeks.first(where: { $0.start == week.start }) else { return week }
            guard hold == .goal, week.start == currentWeek else { return hold == .goal ? week : kept }
            var started = week
            started.plannedMeters = kept.plannedMeters
            started.longMeters = kept.longMeters
            return started
        }
        result.weekOriginals = edited.weekOriginals.filter { $0.key >= nextWeek }
            .merging(base.weekOriginals.filter { $0.key < nextWeek }) { _, kept in kept }
        result.weekOriginals[currentWeek] = weekOriginal(base, week: currentWeek, history: history, today: today)
        var version = result.versions.removeLast()
        let currentIndex = edited.weeks.first { $0.start == currentWeek }?.index
        let baseChanges = base.versions.count > plan.versions.count ? base.versions.last?.changes ?? [] : []
        let text = T.currentWeekKept(hold, from: nextWeek)
        version.summary = "\(version.summary) \(text)"
        version.changes = [TrainerChange(kind: .unchanged, title: T.currentWeekKeptTitle, reason: text)]
            + baseChanges.filter { change in change.day.map { $0 < nextWeek } == true }
            + version.changes.filter { change in
                if let day = change.day { return day >= nextWeek }
                return currentIndex == nil || change.weekIndex != currentIndex
            }
        result.versions.append(version)
        return result
    }

    private static func withoutNewDays(
        _ plan: TrainerPlan, source: TrainerPlan, edit: TrainerEdit, history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        var others = source
        others.structure = plan.structure
        others.dayPreference = plan.dayPreference
        others.target.longerEasyRuns = plan.target.longerEasyRuns
        guard others != plan else { return plan }
        return rebuild(
            plan, from: others, history: history, today: today, now: now, trigger: .edited(edit), summary: "",
            reasons: TrainerChangeReasons(override: T.editedByYouReason, long: T.editedByYouReason), leading: [], notify: { _ in true }
        )
    }
}
