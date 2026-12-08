import Foundation
import Insights
import Metrics
import Storage
import SwiftData
import TrainingCore
import WorkoutAnalysis

enum TrainerHistoryLoader {
    private typealias C = TrainerConstants

    nonisolated static func load(container: ModelContainer, today: Day, since: Day? = nil) -> TrainerHistory {
        let context = ModelContext(container)
        let lower = min(today.adding(days: -C.historyDays), since ?? today)
        let activities = fetchActivities(context: context, from: lower, today: today)
        let runs = activities.filter { ActivityTypeKey.isRun($0.typeKey) }
        let daily = dailyRecords(context: context, from: lower)
        let raceKms = ((try? context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
            .map { $0.distance / 1_000 }
        let inputs = WorkoutAnalysisContext.inputs(records: runs, in: context)
        let deepFrom = today.adding(days: -C.deepAnalysisDays)
        let trainerRuns = runs.map { record in
            trainerRun(record, runs: runs, raceKms: raceKms, inputs: inputs, deep: runDay(record) >= deepFrom)
        }
        return TrainerHistory(
            runs: trainerRuns,
            readiness: series(daily) { $0.readinessScore },
            predictions: predictions(context: context, today: today),
            strength: fetchStrength(context: context, from: lower, today: today),
            predictionSeries: predictionSeries(context: context, today: today, since: since),
            hrv: series(daily) { $0.hrvLastNight },
            restingHeartRate: series(daily) { $0.restingHR },
            sleepSeconds: series(daily) { $0.sleepSeconds },
            dailyLoad: dailyLoad(activities)
        )
    }

    private nonisolated static func fetchActivities(context: ModelContext, from first: Day, today: Day) -> [ActivityRecord] {
        let lower = date(of: first)
        let upper = date(of: today.adding(days: 1))
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= lower && $0.start < upper })
        descriptor.sortBy = [SortDescriptor(\.start)]
        return ((try? context.fetch(descriptor)) ?? []).filter(\.hasStart)
    }

    private nonisolated static func dailyLoad(_ activities: [ActivityRecord]) -> [Day: Double] {
        activities.reduce(into: [:]) { result, record in
            if let load = record.activityTrainingLoad { result[runDay(record), default: 0] += load }
        }
    }

    private nonisolated static func fetchStrength(context: ModelContext, from first: Day, today: Day) -> [TrainerStrengthDone] {
        let lower = date(of: first)
        let upper = date(of: today.adding(days: 1))
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= lower && $0.start < upper })
        descriptor.sortBy = [SortDescriptor(\.start)]
        return ((try? context.fetch(descriptor)) ?? [])
            .filter { $0.hasStart && ActivityTypeKey.isStrength($0.typeKey) }
            .map { TrainerStrengthDone(activityId: $0.activityId, day: runDay($0), name: $0.name, seconds: $0.duration ?? 0) }
    }

    private nonisolated static func trainerRun(
        _ record: ActivityRecord,
        runs: [ActivityRecord],
        raceKms: [Double],
        inputs: WorkoutAnalysisInputs,
        deep: Bool
    ) -> TrainerRun {
        var fadeKm: Int?
        var pauses: Int?
        var firstPauseKm: Int?
        var onTarget: Int?
        var total: Int?
        if deep {
            if let analysis = detailedAnalysis(record: record, history: runs, daily: [], longGoalKm: nil, raceGoalKms: raceKms) {
                fadeKm = analysis.fadeKm
                pauses = analysis.pauseKilometers.count
                firstPauseKm = analysis.pauseKilometers.first.map { Int($0.rounded(.down)) + 1 }
            }
            let analysis = WorkoutAnalysisStore.stored(record) ?? WorkoutAnalysisContext.build(record: record, records: runs, inputs: inputs)
            let active = analysis.blocks.filter { $0.kind == .active }
            if analysis.hasPrescription, !active.isEmpty {
                total = active.count
                onTarget = active.filter { $0.status == .inTarget || $0.status == .faster }.count
            }
        }
        let work = workPace(record)
        return TrainerRun(
            activityId: record.activityId,
            day: runDay(record),
            meters: record.distance ?? 0,
            seconds: record.movingDuration ?? record.duration ?? 0,
            kind: classifyRun(record, longGoalKm: nil, raceGoalKms: raceKms),
            averageHeartRate: record.averageHR,
            fadeKm: fadeKm,
            pauses: pauses,
            firstPauseKm: firstPauseKm,
            activeOnTarget: onTarget,
            activeTotal: total,
            workPaceSeconds: work?.pace,
            workFractioned: work?.fractioned ?? false,
            score: record.scoreValue
        )
    }

    private nonisolated static func dailyRecords(context: ModelContext, from first: Day) -> [DailyRecord] {
        let lower = first.iso
        return (try? context.fetch(FetchDescriptor<DailyRecord>(predicate: #Predicate { $0.day >= lower }))) ?? []
    }

    private nonisolated static func series<Value>(_ records: [DailyRecord], _ value: (DailyRecord) -> Value?) -> [Day: Value] {
        records.reduce(into: [:]) { result, record in
            if let found = value(record), let day = Day(iso: record.day) { result[day] = found }
        }
    }

    private nonisolated static func predictions(context: ModelContext, today: Day) -> [Double: Double] {
        guard let efforts = try? raceEfforts(context: context, today: today) else { return [:] }
        return C.predictionDistances.reduce(into: [:]) { result, distance in
            if let seconds = predict(distance: distance, efforts: efforts, on: today) { result[distance] = seconds }
        }
    }

    private nonisolated static func predictionSeries(context: ModelContext, today: Day, since: Day?) -> [Day: [Double: Double]] {
        guard let efforts = try? raceEfforts(context: context, today: today) else { return [:] }
        let planWeeks = since.map { $0.weekStart.days(until: today.weekStart) / C.weekdayCount } ?? 0
        let starts = (0...max(C.scoreboardWeeks, planWeeks)).map { today.weekStart.adding(days: -$0 * C.weekdayCount) }
        return (starts + [today]).reduce(into: [:]) { result, day in
            let values = C.predictionDistances.reduce(into: [Double: Double]()) { values, distance in
                if let seconds = predict(distance: distance, efforts: efforts, on: day) { values[distance] = seconds }
            }
            if !values.isEmpty { result[day] = values }
        }
    }

    private nonisolated static func runDay(_ record: ActivityRecord) -> Day {
        record.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: record.start)
    }

    private nonisolated static func date(of day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}
