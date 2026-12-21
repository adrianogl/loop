import GarminAPI
import Foundation
import LoopCore

enum WorkoutLaneText {
    private typealias C = WorkoutLaneConstants

    static func title(_ row: WorkoutRowData) -> String {
        let name = PlanText.title(row.title)
        guard !row.isStrength, let distance = row.distanceText, !name.contains(C.kilometerSuffix) else { return name }
        return name + C.space + distance
    }

    static func metrics(_ row: WorkoutRowData) -> String? {
        let parts = [row.paceText, row.durationText].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: WorkoutConstants.metricsSeparator)
    }

    static func chips(_ row: WorkoutRowData, isNew: Bool) -> [String] {
        var chips: [String] = []
        if isNew { chips.append(WorkoutConstants.newBadge) }
        if let record = row.recordPill { chips.append(RecordTextConstants.recordSymbol + record) }
        if let goal = row.goalPill { chips.append(RecordTextConstants.goalSymbol + goal) }
        if StravaActivityId.isStrava(row.activityId) { chips.append(WorkoutConstants.stravaTag) }
        if row.isStrength { chips.append(WorkoutConstants.strengthTag) }
        return chips
    }

    static func plannedTitle(_ item: WorkoutPlannedItem) -> String {
        switch item {
        case .run(let plan): PlanText.title(plan.title)
        case .strength(let workout): workout.title
        }
    }

    static func plannedChip(_ item: WorkoutPlannedItem) -> String {
        switch item {
        case .run: WorkoutConstants.plannedTag
        case .strength: WorkoutConstants.strengthTag
        }
    }

    static func plannedDetail(_ item: WorkoutPlannedItem, fallback: PaceBand?) -> String? {
        switch item {
        case .run(let plan):
            let parts = [
                plan.estimatedMeters.map { TodayText.decimal($0 / WorkoutConstants.metersPerKilometer, fractionDigits: 1) + C.kilometerSuffix },
                PlannedTimeEstimate.total(plan, fallback: fallback).map(RunTimeText.range),
            ].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: WorkoutConstants.metricsSeparator)
        case .strength(let workout):
            return String(format: WorkoutConstants.strengthSetsFormat, workout.totalSets)
        }
    }

    static func plannedSummary(_ items: [WorkoutPlannedItem], today: Day) -> String {
        guard let first = items.first, let day = Day(iso: first.day) else { return WorkoutConstants.plannedTitle }
        return WorkoutConstants.plannedTitle + WorkoutConstants.metricsSeparator + TrainerUpNextText.relativeDay(day, today: today) + C.comma + plannedTitle(first)
    }

    static func weekTitle(_ week: WorkoutWeek) -> String {
        WorkoutListModel.weekLabel(week.start)
    }

    static func listHeadline(_ weeks: [WorkoutWeek], today: Day) -> (String, String?) {
        guard let week = weeks.first(where: { $0.start == today.weekStart }), week.runCount > 0 else {
            guard let last = weeks.first?.rows.first else { return (C.emptyTitle, C.emptyText) }
            return (String(format: C.lastFormat, title(last)), last.score.map { String(format: C.lastScoreFormat, $0) })
        }
        let km = TodayText.decimal(week.kilometers, fractionDigits: 0)
        let runs = week.runCount == 1 ? C.oneRun : String(format: C.runsFormat, week.runCount)
        let score = week.rows.first { !$0.isStrength }?.score
        return (String(format: C.weekFormat, km), runs + (score.map { String(format: C.lastWithScoreFormat, $0) } ?? C.period))
    }

    static func monthHeadline(_ summary: WorkoutCalendarSummary, month: Day) -> (String, String?) {
        let name = WorkoutCalendarModel.monthName(month)
        guard summary.runs > 0 else {
            return (String(format: C.monthEmptyFormat, name), summary.strength > 0 ? strengthLine(summary.strength) : nil)
        }
        let km = TodayText.decimal(summary.kilometers, fractionDigits: 0)
        let runs = summary.runs == 1 ? C.oneWorkout : String(format: C.workoutsFormat, summary.runs)
        return (String(format: C.monthFormat, name, km, runs), summary.strength > 0 ? strengthLine(summary.strength) : nil)
    }

    private static func strengthLine(_ count: Int) -> String {
        count == 1 ? C.oneStrength : String(format: C.strengthFormat, count)
    }
}
