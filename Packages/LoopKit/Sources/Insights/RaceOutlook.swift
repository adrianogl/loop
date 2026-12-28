import Foundation
import Metrics
import Reports
import Storage
import SwiftData
import LoopCore

public func targetRace(in context: ModelContext, today: Day) throws -> RaceRecord? {
    targetRace(among: try context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil })), today: today)
}

public func targetRace(among races: [RaceRecord], today: Day) -> RaceRecord? {
    let upcoming = races
        .filter { $0.deletedAt == nil }
        .compactMap { race in Day(iso: race.day).flatMap { $0 >= today ? (race, $0) : nil } }
        .sorted { $0.1 < $1.1 }
    return (upcoming.first { $0.0.priorityLevel == .a } ?? upcoming.first)?.0
}

public func raceOutlook(context: ModelContext, today: Day, memo: ReportMemo = ReportMemo()) throws -> RaceOutlook {
    raceOutlook(race: try targetRace(in: context, today: today), efforts: try raceEfforts(context: context, today: today, memo: memo), today: today)
}

public func raceEfforts(context: ModelContext, today: Day, memo: ReportMemo = ReportMemo()) throws -> [Effort] {
    let activities = try fetchActivities(context, since: today.adding(days: -InsightsConstants.raceHistoryDays), through: today)
    return try ReportBuilder(context: context, today: today, memo: memo).efforts(from: activities)
}

public func racePredictionHistory(
    distance: Double, context: ModelContext, today: Day, period: MetricPeriod, planStart: Day?, memo: ReportMemo = ReportMemo()
) throws -> PredictionHistory {
    let lower = period.windowStart(today: today, planStart: planStart)
    let activities = try fetchActivities(context, since: lower?.adding(days: -InsightsConstants.raceEffortWindowDays), through: today)
    let efforts = try ReportBuilder(context: context, today: today, memo: memo).efforts(from: activities)
    guard let first = lower ?? efforts.map(\.day).min() else { return PredictionHistory() }
    return predictionHistory(distance: distance, efforts: efforts, activities: activities, from: first, to: today)
}

func raceOutlook(race: RaceRecord?, efforts: [Effort], today: Day) -> RaceOutlook {
    raceOutlook(
        distance: race?.distance ?? 0,
        goalSeconds: race?.goalSeconds,
        efforts: efforts,
        today: today
    )
}

private let raceOutlookCache = MemoCache<RaceOutlookKey, RaceOutlook>(capacity: InsightsConstants.raceOutlookCacheCapacity)

public func raceOutlook(distance raceDistance: Double, goalSeconds: Double?, efforts: [Effort], today: Day) -> RaceOutlook {
    let key = RaceOutlookKey(distance: raceDistance, goalSeconds: goalSeconds, efforts: efforts, today: today)
    return raceOutlookCache.value(for: key) {
        computeRaceOutlook(distance: raceDistance, goalSeconds: goalSeconds, efforts: efforts, today: today)
    }
}

func computeRaceOutlook(distance raceDistance: Double, goalSeconds: Double?, efforts: [Effort], today: Day) -> RaceOutlook {
    typealias C = InsightsConstants
    let distance = raceDistance > 0 ? raceDistance : C.defaultRaceDistance
    let goal = goalSeconds.flatMap { $0 > 0 ? $0 : nil }
    let series = chunkedPredictionSeries(distance: distance, efforts: efforts, from: today.adding(days: -C.yearDays), to: today)
    let current = predict(distance: distance, efforts: efforts, on: today)
    return RaceOutlook(
        distance: distance,
        label: distanceLabel(distance),
        today: current,
        yearAgo: predict(distance: distance, efforts: efforts, on: today.adding(days: -C.yearDays)),
        series: series,
        goalSeconds: goal,
        assessment: goal.flatMap { goal in current.flatMap { assessGoal(goalSeconds: goal, predictionSeconds: $0) } }
    )
}

public func strategyTarget(race: RaceRecord, outlook: RaceOutlook, today: Day, context: ModelContext) throws -> StrategyTarget? {
    if let frozen = race.frozenTargetSeconds, frozen > 0 {
        return StrategyTarget(seconds: frozen, source: .frozen, frozenOn: race.frozenTargetDay.flatMap(Day.init(iso:)))
    }
    let current: StrategyTarget? = if let prediction = outlook.today {
        StrategyTarget(seconds: prediction, source: .todayPrediction, frozenOn: nil)
    } else if let goal = race.goalSeconds, goal > 0 {
        StrategyTarget(seconds: goal, source: .goal, frozenOn: nil)
    } else {
        nil
    }
    guard let current, let raceDay = Day(iso: race.day), today == raceDay.adding(days: -1) else { return current }
    race.frozenTargetSeconds = current.seconds
    race.frozenTargetDay = today.iso
    race.updatedAt = .now
    try context.save()
    return StrategyTarget(seconds: current.seconds, source: .frozen, frozenOn: today)
}

public func freezeEveTargets(in context: ModelContext, today: Day) throws {
    let tomorrow = today.adding(days: 1).iso
    let races = try context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.day == tomorrow && $0.deletedAt == nil }))
        .filter { $0.frozenTargetSeconds == nil }
    guard !races.isEmpty else { return }
    let efforts = try raceEfforts(context: context, today: today)
    for race in races {
        let outlook = raceOutlook(distance: race.distance, goalSeconds: race.goalSeconds, efforts: efforts, today: today)
        _ = try strategyTarget(race: race, outlook: outlook, today: today, context: context)
    }
}
