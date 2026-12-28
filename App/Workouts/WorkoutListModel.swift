import Foundation
import GarminAPI
import Insights
import Storage
import LoopCore
import WorkoutAnalysis

enum WorkoutListModel {
    static func rows(records: [ActivityRecord], goals: [GoalSnapshot] = [], timeline: [Int64: RunRecords]? = nil, races: RaceIndex = RaceIndex()) -> [WorkoutRowData] {
        let timeline = timeline ?? PersonalRecords.timeline(PersonalRecords.runEfforts(records))
        return records
            .filter { ActivityTypeKey.isRun($0.typeKey) || ActivityTypeKey.isStrength($0.typeKey) }
            .sorted { $0.start > $1.start }
            .map { record in
                var data = row(record, races: races)
                guard !data.isStrength else { return data }
                data.recordPill = RecordText.pill(timeline[record.activityId]?.records ?? [])
                data.goalPill = RecordText.goalPill(WorkoutNoticeGoals.metGoals(record: record, goals: goals).count)
                return data
            }
    }

    static func weeks(records: [ActivityRecord], goals: [GoalSnapshot] = [], races: RaceIndex = RaceIndex()) -> [WorkoutWeek] {
        var order: [Day] = []
        var grouped: [Day: [WorkoutRowData]] = [:]
        for row in rows(records: records, goals: goals, races: races) {
            if grouped[row.weekStart] == nil { order.append(row.weekStart) }
            grouped[row.weekStart, default: []].append(row)
        }
        return order.map { start in
            let rows = grouped[start] ?? []
            let runs = rows.filter { !$0.isStrength }
            return WorkoutWeek(
                start: start,
                kilometers: runs.reduce(0) { $0 + ($1.kilometers ?? 0) },
                rows: rows,
                runCount: runs.count,
                strengthCount: rows.count - runs.count
            )
        }
    }

    static func visiblePlanned(planned: [PlannedWorkout], rows: [WorkoutRowData], from today: String = "") -> PlannedVisibility {
        let byDay = Dictionary(grouping: rows, by: \.dayIso)
        var fromPlan: Set<Int64> = []
        var visible: [PlannedWorkout] = []
        for plan in planned {
            let sameDay = byDay[plan.day] ?? []
            let match = sameDay.first { row in row.names.contains { $0.caseInsensitiveCompare(plan.title) == .orderedSame } }
                ?? (sameDay.count == 1 ? sameDay.first : nil)
            if let match {
                fromPlan.insert(match.activityId)
            } else if plan.day >= today {
                visible.append(plan)
            }
        }
        return PlannedVisibility(visible: visible.sorted { $0.day > $1.day }, fromPlanIds: fromPlan)
    }

    static func plannedItems(runs: [PlannedWorkout], strength: [StrengthWorkout], doneStrengthDays: Set<String>) -> [WorkoutPlannedItem] {
        let strengthItems = strength.filter { !doneStrengthDays.contains($0.day) }.map(WorkoutPlannedItem.strength)
        return (runs.map(WorkoutPlannedItem.run) + strengthItems).sorted { $0.day == $1.day ? $0.id < $1.id : $0.day > $1.day }
    }

    static func plannedEnd(today: Day, mfitEnd: String?, planEnd: Day?) -> Day {
        let minimum = today.adding(days: WorkoutConstants.plannedDays)
        let maximum = today.adding(days: WorkoutConstants.plannedMaxDays)
        let latest = ([minimum, planEnd, mfitEnd.flatMap(Day.init(iso:))].compactMap { $0 }).max() ?? minimum
        return min(latest, maximum)
    }

    static func row(_ record: ActivityRecord, races: RaceIndex = RaceIndex()) -> WorkoutRowData {
        let distance = record.distance.flatMap { $0 > 0 ? $0 : nil }
        let duration = movingSeconds(record)
        let isRun = ActivityTypeKey.isRun(record.typeKey)
        let isFreeRun = races.isFreeRun(record)
        return WorkoutRowData(
            activityId: record.activityId,
            title: record.displayTitle,
            names: [record.workoutName, record.name].compactMap { $0 },
            dayIso: Day.today(now: record.start).iso,
            dateText: dateText(record.start),
            distanceText: distance.map(distanceText),
            durationText: duration.map(clockText),
            paceText: isRun ? pace(distance: distance, duration: duration).map { paceText(secondsPerKilometer: $0) } : nil,
            hasPrescription: record.workoutName != nil,
            score: isRun && !isFreeRun ? record.scoreValue : nil,
            kilometers: distance.map { $0 / WorkoutConstants.metersPerKilometer },
            zoneShares: zoneShares(record.zoneSeconds),
            weekStart: Day.today(now: record.start).weekStart,
            isStrength: ActivityTypeKey.isStrength(record.typeKey),
            scorePending: isRun && ScoreReadiness.pending(record) != nil,
            isFreeRun: isFreeRun,
            movingSeconds: duration,
            averageHeartRate: isRun || ActivityTypeKey.isStrength(record.typeKey) ? record.averageHR.flatMap { $0 > 0 ? $0 : nil } : nil
        )
    }

    private static func zoneShares(_ seconds: [Double]) -> [Double] {
        let total = seconds.reduce(0, +)
        return total > 0 ? seconds.map { $0 / total } : []
    }

    static func pace(distance: Double?, duration: Double?) -> Double? {
        guard let distance, let duration else { return nil }
        return duration / (distance / WorkoutConstants.metersPerKilometer)
    }

    static func paceText(secondsPerKilometer: Double) -> String {
        "\(clockText(secondsPerKilometer))\(WorkoutConstants.paceUnit)"
    }

    static func paceClock(metersPerSecond speed: Double?) -> String? {
        guard let speed, speed > 0 else { return nil }
        return clockText(WorkoutConstants.metersPerKilometer / speed)
    }

    static func paceText(metersPerSecond speed: Double?) -> String? {
        guard let speed, speed > 0 else { return nil }
        return paceText(secondsPerKilometer: WorkoutConstants.metersPerKilometer / speed)
    }

    static func movingSeconds(_ record: ActivityRecord) -> Double? {
        (record.movingDuration.flatMap { $0 > 0 ? $0 : nil } ?? record.duration).flatMap { $0 > 0 ? $0 : nil }
    }

    static func distanceText(_ meters: Double) -> String {
        "\(WorkoutFormat.kilometers(meters)) \(WorkoutConstants.distanceUnit)"
    }

    static func clockText(_ seconds: Double) -> String {
        WorkoutFormat.clock(seconds)
    }

    static func dateText(_ date: Date) -> String {
        guard date > .distantPast else { return "" }
        return date.formatted(
            .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()
                .locale(WorkoutConstants.locale)
        )
    }
}
