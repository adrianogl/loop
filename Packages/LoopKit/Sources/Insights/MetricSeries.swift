import Foundation
import Metrics
import Reports
import Storage
import SwiftData
import Sync
import LoopCore

public func metricSeries(
    _ kind: MetricKind, context: ModelContext, today: Day, period: MetricPeriod, planStart: Day? = nil, memo: ReportMemo = ReportMemo()
) throws -> MetricSeries {
    typealias C = InsightsConstants
    let windowStart = period.windowStart(today: today, planStart: planStart)
    let lower = windowStart.map { $0.adding(days: -C.yearDays) }
    let raw = try rawMetric(kind, context: context, since: lower, today: today, memo: memo)
    let isVisible = { (point: (Day, Double)) in point.0 <= today && (lower.map { point.0 >= $0 } ?? true) }
    let values = raw.values.filter(isVisible)
    let start = windowStart ?? values.first?.0 ?? today
    let points = values.filter { $0.0 >= start }
    let steadyTrend = trend(raw, values: values).filter(isVisible)
    let isRolling = raw.trendRule == .rolling
    let line = isRolling ? movingAverage(points, days: C.movingAverageDays) : steadyTrend.filter { $0.0 >= start }
    let stats = isRolling ? metricStats(points) : metricStats(points, trend: line)
    return MetricSeries(
        kind: kind,
        points: points,
        trend: line,
        trendRule: raw.trendRule,
        normalBand: points.isEmpty ? nil : raw.normalBand,
        stats: stats,
        monthly: monthlyMeans(points),
        lastYear: shiftedOneYear(isRolling ? values : steadyTrend, start: start, today: today),
        reading: reading(kind, stats: stats),
        events: raw.events.filter { $0.day > start && $0.day <= today }
    )
}

private func trend(_ raw: RawMetric, values: [(Day, Double)]) -> [(Day, Double)] {
    typealias C = InsightsConstants
    switch raw.trendRule {
    case .runs: return movingMedian(raw.trendSource ?? values, days: C.runTrendDays)
    case .threshold: return raw.trendSource ?? values
    case .daily: return fullWindows(movingAverage(values, days: C.movingAverageDays), days: C.movingAverageDays)
    case .rolling: return []
    }
}

func rawMetric(_ kind: MetricKind, context: ModelContext, since lower: Day?, today: Day, memo: ReportMemo = ReportMemo()) throws -> RawMetric {
    typealias C = InsightsConstants
    switch kind {
    case .restingHeartRate:
        return RawMetric(values: try dailyValues(context, since: lower, today: today) { $0.restingHR.map(Double.init) }, trendRule: .daily)
    case .sleep:
        return RawMetric(values: try dailyValues(context, since: lower, today: today) { $0.sleepScore.map(Double.init) }, trendRule: .daily)
    case .bodyBattery:
        return RawMetric(values: try dailyValues(context, since: lower, today: today) { $0.bodyBatteryMorningMax.map(Double.init) }, trendRule: .daily)
    case .hrv:
        let records = try fetchDaily(context, since: lower, through: today)
        let band = records.reversed().lazy.compactMap { _, record -> ClosedRange<Double>? in
            guard let low = record.hrvBalancedLow, let high = record.hrvBalancedUpper, low <= high else { return nil }
            return low...high
        }.first
        return RawMetric(values: records.compactMap { day, record in record.hrvLastNight.map { (day, $0) } }, normalBand: band, trendRule: .daily)
    case .vo2max:
        let runs = try fetchActivities(context, since: nil, through: today).filter(isRun)
        let measured = runs.compactMap { run in run.vo2max.map { (activityDay(run), $0) } }
        let smoothed = smoothedVo2max(measured)
        var latest: [Day: Double] = [:]
        for (day, value) in smoothed { latest[day] = value }
        return RawMetric(values: latest.map { ($0.key, $0.value) }.sorted { $0.0 < $1.0 }, trendRule: .runs, trendSource: measured)
    case .fitness:
        let activities = try fetchActivities(context, since: nil, through: today)
        let load = ReportBuilder(context: context, today: today, memo: memo).dailyLoad(activities)
        guard let first = load.keys.min(), first <= today else { return RawMetric(values: []) }
        return RawMetric(values: fitnessFatigueForm(dailyLoad: load, from: first, to: today).map { ($0.day, $0.fitness) })
    case .monthlyVolume:
        let runs = try fetchActivities(context, since: lower?.adding(days: -C.volumeWindowDays), through: today).filter(isRun)
        var km: [Day: Double] = [:]
        for run in runs { km[activityDay(run), default: 0] += (run.distance ?? 0) / C.metersPerKm }
        return RawMetric(values: rolling(keys: Set(km.keys), since: lower, today: today, window: C.volumeWindowDays) { days in
            days.reduce(0) { $0 + (km[$1] ?? 0) }
        })
    case .loadFocus:
        let activities = try fetchActivities(context, since: lower?.adding(days: -C.focusWindowDays), through: today)
        let thresholdAvailable = try hasThreshold(context, today: today)
        var items: [Day: [(load: Double, zoneSeconds: [Double])]] = [:]
        for activity in activities {
            let seconds = focusZoneSeconds(activity, thresholdAvailable: thresholdAvailable)
            guard let load = activity.activityTrainingLoad, seconds.count == C.zoneCount else { continue }
            items[activityDay(activity), default: []].append((load, seconds))
        }
        return RawMetric(values: rolling(keys: Set(items.keys), since: lower, today: today, window: C.focusWindowDays) { days in
            loadFocus(days.flatMap { items[$0] ?? [] }).map { $0.lowAerobic * C.percent }
        })
    case .zoneDistribution:
        let runs = try fetchActivities(context, since: lower?.adding(days: -C.focusWindowDays), through: today).filter(isRun)
        let thresholdAvailable = try hasThreshold(context, today: today)
        var seconds: [Day: [Double]] = [:]
        for run in runs {
            let runSeconds = focusZoneSeconds(run, thresholdAvailable: thresholdAvailable)
            guard runSeconds.count == C.zoneCount else { continue }
            let current = seconds[activityDay(run)] ?? Array(repeating: 0, count: C.zoneCount)
            seconds[activityDay(run)] = zip(current, runSeconds).map { $0 + $1 }
        }
        return RawMetric(values: rolling(keys: Set(seconds.keys), since: lower, today: today, window: C.focusWindowDays) { days in
            let zones = days.compactMap { seconds[$0] }
            let total = zones.reduce(0) { $0 + $1.reduce(0, +) }
            guard total > 0 else { return nil }
            return zones.reduce(0) { $0 + $1.prefix(C.lowZoneCount).reduce(0, +) } / total * C.percent
        })
    case .zone2Pace:
        var zone2ByDay: [Day: ClosedRange<Int>?] = [:]
        return try runMetric(context, since: lower, today: today) { run in
            let day = activityDay(run)
            if zone2ByDay[day] == nil { zone2ByDay[day] = .some(zone2Range(try runningZones(on: day, context))) }
            guard let zone2 = zone2ByDay[day] ?? nil else { return nil }
            return samples(of: run).flatMap { zone2Pace($0, zone2: zone2) }
        }
    case .thresholdPace:
        let activities = try fetchActivities(context, since: nil, through: today)
        let sessions = try ReportBuilder(context: context, today: today, memo: memo).thresholdSessions(from: activities)
        if !sessions.isEmpty {
            return RawMetric(
                values: dailyMeans(thresholdWorkPaces(sessions)), trendRule: .threshold,
                trendSource: thresholdWorkSeries(sessions, since: lower, today: today)
            )
        }
        guard let lthr = try thresholdHeartRate(on: today, in: context) else { return RawMetric(values: []) }
        return try runMetric(context, since: lower, today: today) { run in
            samples(of: run).flatMap { thresholdPace([$0], lthr: lthr) }
        }
    case .thresholdHeartRate:
        guard let lthr = try thresholdHeartRate(on: today, in: context) else { return RawMetric(values: []) }
        return RawMetric(values: [(today, Double(lthr))])
    case .durability:
        return try runMetric(context, since: lower, today: today) { run in
            ReportBuilder.isContinuous(run) ? samples(of: run).flatMap(decoupling) : nil
        }
    case .hillStrength:
        return try runMetric(context, since: lower, today: today) { samples(of: $0).flatMap(hillIndex) }
    case .cadence:
        return try runMetric(context, since: lower, today: today) { $0.averageRunningCadenceInStepsPerMinute }
    case .groundContact:
        return try runMetric(context, since: lower, today: today) { $0.avgGroundContactTime }
    case .verticalOscillation:
        return try runMetric(context, since: lower, today: today) { $0.avgVerticalOscillation }
    case .prediction1k, .prediction3k, .prediction5k, .prediction10k, .predictionHalf, .predictionFull:
        guard let distance = C.predictionDistances[kind] else { return RawMetric(values: []) }
        let activities = try fetchActivities(context, since: lower?.adding(days: -C.raceEffortWindowDays), through: today)
        let efforts = try ReportBuilder(context: context, today: today, memo: memo).efforts(from: activities)
        guard let first = lower ?? efforts.map(\.day).min() else { return RawMetric(values: []) }
        let history = predictionHistory(distance: distance, efforts: efforts, activities: activities, from: first, to: today)
        return RawMetric(values: history.points, events: history.events)
    }
}

private func thresholdWorkSeries(_ sessions: [TrainingSession], since lower: Day?, today: Day) -> [(Day, Double)] {
    Set(sessions.map(\.day))
        .filter { day in day <= today && (lower.map { day >= $0 } ?? true) }
        .sorted()
        .compactMap { day in thresholdWorkPace(sessions, on: day).map { (day, $0) } }
}

private func dailyValues(_ context: ModelContext, since lower: Day?, today: Day, value: (DailyRecord) -> Double?) throws -> [(Day, Double)] {
    try fetchDaily(context, since: lower, through: today).compactMap { day, record in value(record).map { (day, $0) } }
}

private func runMetric(_ context: ModelContext, since lower: Day?, today: Day, value: (ActivityRecord) throws -> Double?) throws -> RawMetric {
    let runs = try fetchActivities(context, since: lower, through: today).filter(isRun)
    let measured = try runs.compactMap { run in try value(run).map { (activityDay(run), $0) } }
    return RawMetric(values: dailyMeans(measured), trendRule: .runs, trendSource: measured)
}

private func rolling(keys: Set<Day>, since lower: Day?, today: Day, window: Int, value: ([Day]) -> Double?) -> [(Day, Double)] {
    guard let earliest = keys.min() else { return [] }
    var day = max(earliest, lower ?? earliest)
    var result: [(Day, Double)] = []
    while day <= today {
        let days = (0..<window).map { day.adding(days: -$0) }
        if let current = value(days) { result.append((day, current)) }
        day = day.adding(days: 1)
    }
    return result
}

func movingAverage(_ points: [(Day, Double)], days: Int) -> [(Day, Double)] {
    var result: [(Day, Double)] = []
    var start = 0
    var sum = 0.0
    for (index, point) in points.enumerated() {
        sum += point.1
        let first = point.0.adding(days: 1 - days)
        while points[start].0 < first {
            sum -= points[start].1
            start += 1
        }
        result.append((point.0, sum / Double(index - start + 1)))
    }
    return result
}

private func fullWindows(_ trend: [(Day, Double)], days: Int) -> [(Day, Double)] {
    guard let first = trend.first?.0.adding(days: days - 1), trend.contains(where: { $0.0 >= first }) else { return trend }
    return trend.filter { $0.0 >= first }
}

func movingMedian(_ points: [(Day, Double)], days: Int) -> [(Day, Double)] {
    let sorted = points.sorted { $0.0 < $1.0 }
    var start = 0
    var result: [(Day, Double)] = []
    for (index, point) in sorted.enumerated() where index == sorted.count - 1 || sorted[index + 1].0 != point.0 {
        let first = point.0.adding(days: 1 - days)
        while sorted[start].0 < first { start += 1 }
        if let value = median(sorted[start...index].map(\.1)) { result.append((point.0, value)) }
    }
    return result
}

func monthlyMeans(_ points: [(Day, Double)]) -> [(Day, Double)] {
    var groups: [Day: [Double]] = [:]
    for (day, value) in points {
        groups[Day(year: day.year, month: day.month, day: 1), default: []].append(value)
    }
    return groups.compactMap { month, values in average(values).map { (month, $0) } }.sorted { $0.0 < $1.0 }
}

func metricStats(_ points: [(Day, Double)]) -> MetricStats {
    let values = points.map(\.1)
    var change: Double?
    if values.count >= 2, let first = values.first, let last = values.last { change = last - first }
    return MetricStats(current: values.last, average: average(values), minimum: values.min(), maximum: values.max(), change: change)
}

func metricStats(_ points: [(Day, Double)], trend: [(Day, Double)]) -> MetricStats {
    var stats = metricStats(trend)
    stats.minimum = points.map(\.1).min()
    stats.maximum = points.map(\.1).max()
    return stats
}

func reading(_ kind: MetricKind, stats: MetricStats) -> String {
    typealias C = InsightsConstants
    guard let current = stats.current, let name = C.metricNames[kind], let format = C.metricFormats[kind] else { return C.noDataReading }
    var direction = C.steady
    if let change = stats.change, let mean = stats.average, abs(change) >= C.stableFraction * abs(mean) {
        switch format {
        case .pace: direction = change > 0 ? C.gotSlower : C.gotFaster
        case .duration: direction = change > 0 ? C.gotSlowerFeminine : C.gotFasterFeminine
        default: direction = change > 0 ? C.rose : C.fell
        }
    }
    return "\(name): \(formatted(current, format)), \(direction) no período."
}

func formatted(_ value: Double, _ format: MetricFormat) -> String {
    switch format {
    case .pace:
        let seconds = Int(value.rounded())
        return String(format: "%d:%02d/km", seconds / 60, seconds % 60)
    case .duration:
        let seconds = Int(value.rounded())
        if seconds >= 3_600 { return String(format: "%d:%02d:%02d", seconds / 3_600, seconds % 3_600 / 60, seconds % 60) }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    case .number(let decimals, let unit):
        return String(format: "%.\(decimals)f", value).replacingOccurrences(of: ".", with: ",") + unit
    }
}
