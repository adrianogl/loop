import WorkoutAnalysis
import FITReader
import Foundation
import Metrics
import Storage
import SwiftData
import Sync
import LoopCore

func activityDay(_ activity: ActivityRecord) -> Day {
    Day.today(in: .current, now: activity.start)
}

func isRun(_ activity: ActivityRecord) -> Bool {
    activity.hasStart && ActivityTypeKey.isRun(activity.typeKey)
}

func startOfDay(_ day: Day) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
}

func fetchActivities(_ context: ModelContext, since day: Day?, through today: Day) throws -> [ActivityRecord] {
    let upper = startOfDay(today.adding(days: 1))
    var descriptor: FetchDescriptor<ActivityRecord>
    if let day {
        let lower = startOfDay(day)
        descriptor = FetchDescriptor(predicate: #Predicate { $0.start >= lower && $0.start < upper })
    } else {
        descriptor = FetchDescriptor(predicate: #Predicate { $0.start < upper })
    }
    descriptor.sortBy = [SortDescriptor(\.start)]
    return try context.fetch(descriptor).filter(\.hasStart)
}

func fetchDaily(_ context: ModelContext, since day: Day?, through today: Day) throws -> [(Day, DailyRecord)] {
    let upper = today.iso
    var descriptor: FetchDescriptor<DailyRecord>
    if let day {
        let lower = day.iso
        descriptor = FetchDescriptor(predicate: #Predicate { $0.day >= lower && $0.day <= upper })
    } else {
        descriptor = FetchDescriptor(predicate: #Predicate { $0.day <= upper })
    }
    descriptor.sortBy = [SortDescriptor(\.day)]
    return try context.fetch(descriptor).compactMap { record in Day(iso: record.day).map { ($0, record) } }
}

func runningZones(on day: Day, _ context: ModelContext) throws -> HeartRateZones? {
    if let threshold = try thresholdHeartRate(on: day, in: context) {
        return thresholdZones(thresholdHeartRate: threshold)
    }
    let record = try runningZonesRecord(in: context)
    let floors = [record?.zone1Floor, record?.zone2Floor, record?.zone3Floor, record?.zone4Floor, record?.zone5Floor].compactMap { $0 }
    guard floors.count == InsightsConstants.zoneCount else { return nil }
    return HeartRateZones(floors: floors, maxHeartRate: try estimatedMaxHeartRate(on: day, in: context))
}

func hasThreshold(_ context: ModelContext, today: Day) throws -> Bool {
    try thresholdHeartRate(on: today, in: context) != nil
}

func zone2Range(_ zones: HeartRateZones?) -> ClosedRange<Int>? {
    guard let floors = zones?.floors, floors.count > 2, floors[2] - 1 >= floors[1] else { return nil }
    return floors[1]...(floors[2] - 1)
}

func focusZoneSeconds(_ activity: ActivityRecord, thresholdAvailable: Bool) -> [Double] {
    thresholdAvailable && isRun(activity) ? activity.thresholdZoneSeconds : activity.zoneSeconds
}

func samples(of activity: ActivityRecord) -> [FITSample]? {
    guard activity.samplesData != nil else { return nil }
    return SampleStore.samples(activity)
}

func dailyMeans(_ values: [(Day, Double)]) -> [(Day, Double)] {
    var sums: [Day: (total: Double, count: Int)] = [:]
    for (day, value) in values where value.isFinite {
        let current = sums[day] ?? (0, 0)
        sums[day] = (current.total + value, current.count + 1)
    }
    return sums.map { ($0.key, $0.value.total / Double($0.value.count)) }.sorted { $0.0 < $1.0 }
}

func average(_ values: [Double]) -> Double? {
    values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
}

func distanceLabel(_ meters: Double) -> String {
    if let label = InsightsConstants.distanceLabels[meters] { return label }
    let km = meters / InsightsConstants.metersPerKm
    let text = km.rounded() == km ? String(format: "%.0f", km) : String(format: "%.1f", km)
    return text.replacingOccurrences(of: ".", with: ",") + InsightsConstants.kmSuffix
}

func chunkedPredictionSeries(distance: Double, efforts: [Effort], from: Day, to: Day) -> [(Day, Double)] {
    predictionSeries(distance: distance, efforts: efforts, from: from, to: to)
}

func predictionHistory(distance: Double, efforts: [Effort], activities: [ActivityRecord], from: Day, to: Day) -> PredictionHistory {
    var history = predictionHistory(distance: distance, efforts: efforts, from: from, to: to)
    let days = Set(history.events.filter { $0.kind != nil && $0.kilometers == nil }.map(\.day))
    guard !days.isEmpty else { return history }
    let kilometers = activities.filter(isRun).reduce(into: [Day: Double]()) { result, run in
        let day = activityDay(run)
        guard days.contains(day), let distance = run.distance else { return }
        result[day] = max(result[day] ?? 0, distance / InsightsConstants.metersPerKm)
    }
    history.events = history.events.map { event in
        var event = event
        if event.kind != nil { event.kilometers = event.kilometers ?? kilometers[event.day] }
        return event
    }
    return history
}
