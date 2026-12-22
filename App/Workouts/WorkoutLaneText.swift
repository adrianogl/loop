import GarminAPI
import Foundation
import LoopCore

enum WorkoutLaneText {
    private typealias C = WorkoutLaneConstants

    static func title(_ row: WorkoutRowData) -> String {
        row.isStrength ? WorkoutConstants.strengthTitle : PlanText.title(row.title)
    }

    static func metrics(_ row: WorkoutRowData) -> String? {
        let name = PlanText.title(row.title)
        let heartRate = row.averageHeartRate.map { String(format: WorkoutConstants.heartRateFormat, Int($0.rounded())) }
        let parts = row.isStrength
            ? [name == WorkoutConstants.strengthTitle ? nil : name, row.movingSeconds.map(RunTimeText.total)]
            : [row.distanceText, row.paceText, heartRate ?? row.durationText]
        let shown = parts.compactMap { $0 }
        return shown.isEmpty ? nil : shown.joined(separator: WorkoutConstants.metricsSeparator)
    }

    static func chips(_ row: WorkoutRowData, isNew: Bool) -> [String] {
        var chips: [String] = []
        if isNew { chips.append(WorkoutConstants.newBadge) }
        if let record = row.recordPill { chips.append(RecordTextConstants.recordSymbol + record) }
        if let goal = row.goalPill { chips.append(RecordTextConstants.goalSymbol + goal) }
        if StravaActivityId.isStrava(row.activityId) { chips.append(WorkoutConstants.stravaTag) }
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
}
