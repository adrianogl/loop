import FITReader
import Foundation
import Insights
import Metrics
import Storage
import SwiftData
import LoopCore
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
        let table = predictionTable(context: context, today: today, since: since)
        let pauses = recentPauses(runs, from: deepFrom)
        let places = pauses.flatMap { StopCrossings.places($0.value, activityId: $0.key) }
        let map = CrossingMapStore.points()
        let trainerRuns = runs.map { record in
            trainerRun(record, runs: runs, raceKms: raceKms, inputs: inputs, pauses: pauses[record.activityId]) { pause in
                StopCrossings.isRepeated(pause, activityId: record.activityId, places: places) || StopCrossings.isNearMapCrossing(pause, map: map)
            }
        }
        return TrainerHistory(
            runs: trainerRuns,
            readiness: series(daily) { $0.readinessScore },
            predictions: table[today] ?? [:],
            strength: fetchStrength(context: context, from: lower, today: today),
            predictionSeries: table,
            hrv: series(daily) { $0.hrvLastNight },
            restingHeartRate: series(daily) { $0.restingHR },
            sleepSeconds: series(daily) { $0.sleepSeconds },
            dailyLoad: dailyLoad(activities),
            syncedOn: syncedOn(context: context)
        )
    }

    nonisolated static func pauseTiles(container: ModelContainer, today: Day) -> Set<CrossingTile> {
        let context = ModelContext(container)
        let from = today.adding(days: -C.deepAnalysisDays)
        let runs = fetchActivities(context: context, from: from, today: today).filter { ActivityTypeKey.isRun($0.typeKey) }
        return Set(recentPauses(runs, from: from).values.joined().flatMap(StopCrossings.tiles(near:)))
    }

    private nonisolated static func recentPauses(_ runs: [ActivityRecord], from: Day) -> [Int64: [RunPause]] {
        Dictionary(
            runs.filter { runDay($0) >= from }.map { ($0.activityId, runContinuity(SampleStore.samples($0))?.pauses ?? []) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private nonisolated static func fetchActivities(context: ModelContext, from first: Day, today: Day) -> [ActivityRecord] {
        let lower = date(of: first)
        let upper = date(of: today.adding(days: 1))
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= lower && $0.start < upper })
        descriptor.sortBy = [SortDescriptor(\.start)]
        return ((try? context.fetch(descriptor)) ?? []).filter(\.hasStart)
    }

    private nonisolated static func syncedOn(context: ModelContext) -> Day? {
        let states = (try? context.fetch(FetchDescriptor<SyncState>(predicate: #Predicate { $0.firstLoadCompleted }))) ?? []
        return states.compactMap(\.lastSync).max().map { Day.today(now: $0) }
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
        pauses runPauses: [RunPause]?,
        isCrossing: (RunPause) -> Bool
    ) -> TrainerRun {
        var fadeKm: Int?
        var driftPercent: Double?
        var pauses: Int?
        var firstPauseKm: Int?
        var pausesExcludeRests = false
        var crossingStops: Int?
        var target: BlockTarget?
        if let runPauses {
            if let analysis = detailedAnalysis(record: record, history: runs, daily: [], longGoalKm: nil, raceGoalKms: raceKms) {
                fadeKm = analysis.fadeKm
                driftPercent = analysis.kpis.driftPercent
                let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
                let unplanned = PlannedStops.unplanned(runPauses, structure: structure, isCrossing: isCrossing)
                pauses = unplanned.count
                firstPauseKm = unplanned.first.map { Int(($0.startMeters / TrainerHistoryLoaderConstants.metersPerKilometer).rounded(.down)) + 1 }
                pausesExcludeRests = structure != nil
                crossingStops = structure == nil ? nil : PlannedStops.crossings(runPauses, structure: structure, isCrossing: isCrossing).count
            }
            let analysis = WorkoutAnalysisStore.stored(record) ?? WorkoutAnalysisContext.build(record: record, records: runs, inputs: inputs)
            if analysis.hasPrescription { target = blockTarget(analysis.blocks) }
        }
        let work = workPace(record)
        let blocks = blockWork(record)
        return TrainerRun(
            activityId: record.activityId,
            day: runDay(record),
            meters: record.distance ?? 0,
            seconds: record.movingDuration ?? record.duration ?? 0,
            kind: classifyRun(record, longGoalKm: nil, raceGoalKms: raceKms),
            averageHeartRate: record.averageHR,
            fadeKm: fadeKm,
            driftPercent: driftPercent,
            pauses: pauses,
            firstPauseKm: firstPauseKm,
            pausesExcludeRests: pausesExcludeRests,
            crossingStops: crossingStops,
            activeOnTarget: target?.onTarget,
            activeTotal: target?.total,
            activeOnTargetMeters: target?.onTargetMeters,
            activeMeters: target?.meters,
            workPaceSeconds: work?.pace,
            workFractioned: work?.fractioned ?? false,
            score: record.scoreValue,
            blocksPaceSeconds: blocks?.paceSeconds,
            blocksHeartRate: blocks?.heartRate,
            zoneSeconds: record.thresholdZoneSeconds.isEmpty ? nil : record.thresholdZoneSeconds,
            isFree: inputs.races.isFreeRun(record),
            isMarathonPace: isMarathonPaceByName(record)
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

    private nonisolated static func predictionTable(context: ModelContext, today: Day, since: Day?) -> [Day: [Double: Double]] {
        guard let efforts = try? raceEfforts(context: context, today: today) else { return [:] }
        let planWeeks = since.map { $0.weekStart.days(until: today.weekStart) / C.weekdayCount } ?? 0
        let starts = (0...max(C.scoreboardWeeks, planWeeks)).map { today.weekStart.adding(days: -$0 * C.weekdayCount) }
        return Insights.predictionTable(distances: C.predictionDistances, efforts: efforts, days: starts + [today])
    }

    private nonisolated static func runDay(_ record: ActivityRecord) -> Day {
        record.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: record.start)
    }

    private nonisolated static func date(of day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}
