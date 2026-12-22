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

    static func weeks(records: [ActivityRecord], goals: [GoalSnapshot] = [], plannedKilometers: [Day: Double] = [:], races: RaceIndex = RaceIndex()) -> [WorkoutWeek] {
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
                plannedKilometers: plannedKilometers[start],
                strengthCount: rows.count - runs.count
            )
        }
    }

    static func week(start: Day, records: [ActivityRecord], plannedKilometers: Double?) -> WorkoutWeek? {
        let planned = plannedKilometers.map { [start: $0] } ?? [:]
        if let week = weeks(records: records, plannedKilometers: planned).first(where: { $0.start == start }) { return week }
        guard let plannedKilometers, plannedKilometers > 0 else { return nil }
        return WorkoutWeek(start: start, kilometers: 0, rows: [], runCount: 0, plannedKilometers: plannedKilometers)
    }

    static func filtered(_ weeks: [WorkoutWeek], by filter: WorkoutKindFilter) -> [WorkoutWeek] {
        guard filter != .all else { return weeks }
        return weeks.compactMap { week in
            let rows = week.rows.filter { matches($0, filter: filter) }
            guard !rows.isEmpty else { return nil }
            return WorkoutWeek(start: week.start, kilometers: week.kilometers, rows: rows, runCount: week.runCount, plannedKilometers: week.plannedKilometers, strengthCount: week.strengthCount)
        }
    }

    static func matches(_ row: WorkoutRowData, filter: WorkoutKindFilter) -> Bool {
        switch filter {
        case .all: true
        case .run: !row.isStrength
        case .strength: row.isStrength
        }
    }

    static func plannedKilometers(planned: [PlannedWorkout], cached: [String: Double], plan: [Day: Double] = [:]) -> [Day: Double] {
        var weeks: [Day: Double] = [:]
        for workout in planned {
            guard let start = Day(iso: workout.day)?.weekStart, let meters = workout.estimatedMeters, meters > 0 else { continue }
            weeks[start, default: 0] += meters / WorkoutConstants.metersPerKilometer
        }
        for (iso, km) in cached where km > 0 {
            if let start = Day(iso: iso) { weeks[start] = km }
        }
        weeks.merge(plan.filter { $0.value > 0 }) { _, trainer in trainer }
        return weeks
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

    static func plannedItems(runs: [PlannedWorkout], strength: [StrengthWorkout], doneStrengthDays: Set<String>, filter: WorkoutKindFilter) -> [WorkoutPlannedItem] {
        let runItems = filter == .strength ? [] : runs.map(WorkoutPlannedItem.run)
        let strengthItems = filter == .run ? [] : strength.filter { !doneStrengthDays.contains($0.day) }.map(WorkoutPlannedItem.strength)
        return (runItems + strengthItems).sorted { $0.day == $1.day ? $0.id < $1.id : $0.day > $1.day }
    }

    static func plannedEnd(today: Day, mfitEnd: String?, planEnd: Day?) -> Day {
        let minimum = today.adding(days: WorkoutConstants.plannedDays)
        let maximum = today.adding(days: WorkoutConstants.plannedMaxDays)
        let latest = ([minimum, planEnd, mfitEnd.flatMap(Day.init(iso:))].compactMap { $0 }).max() ?? minimum
        return min(latest, maximum)
    }

    static func plannedGroups(_ items: [WorkoutPlannedItem]) -> [WorkoutPlannedWeek] {
        Dictionary(grouping: items) { Day(iso: $0.day)?.weekStart ?? Day(year: 1970, month: 1, day: 1) }
            .map { WorkoutPlannedWeek(start: $0.key, items: $0.value.sorted { $0.day == $1.day ? $0.id < $1.id : $0.day > $1.day }) }
            .sorted { $0.start > $1.start }
    }

    static func weekLabel(_ start: Day) -> String {
        let end = start.adding(days: 6)
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = start.month == end.month ? WorkoutConstants.weekDayFormat : WorkoutConstants.weekMonthFormat
        let first = formatter.string(from: start.chartDate)
        formatter.dateFormat = WorkoutConstants.weekMonthFormat
        let last = formatter.string(from: end.chartDate)
        return String(format: WorkoutConstants.weekRangeFormat, first, last).replacingOccurrences(of: ".", with: "")
    }

    static func weekSummary(_ week: WorkoutWeek) -> String {
        guard week.runCount > 0 || week.plannedProgress != nil else { return String(format: WorkoutConstants.weekStrengthOnlyFormat, week.strengthCount) }
        let runs = runSummary(week)
        return week.strengthCount > 0 ? String(format: WorkoutConstants.weekStrengthFormat, runs, week.strengthCount) : runs
    }

    private static func runSummary(_ week: WorkoutWeek) -> String {
        let km = TodayText.decimal(week.kilometers, fractionDigits: 1)
        if week.plannedProgress != nil, let planned = week.plannedKilometers {
            let plannedText = TodayText.decimal(planned, fractionDigits: 1)
            if week.runCount == 0 { return String(format: WorkoutConstants.weekPlannedOnlyFormat, km, plannedText) }
            return week.runCount == 1
                ? String(format: WorkoutConstants.weekPlannedSingular, km, plannedText)
                : String(format: WorkoutConstants.weekPlannedFormat, km, plannedText, week.runCount)
        }
        return week.runCount == 1
            ? String(format: WorkoutConstants.weekSummarySingular, km)
            : String(format: WorkoutConstants.weekSummaryFormat, km, week.runCount)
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
            movingSeconds: duration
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
        "\(clockText(secondsPerKilometer)) \(WorkoutConstants.paceUnit)"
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
