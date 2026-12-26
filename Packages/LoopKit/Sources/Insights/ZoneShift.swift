import LoopCore
import Storage
import SwiftData

public func runZoneSeconds(_ runs: [ActivityRecord], context: ModelContext, today: Day) throws -> [ZoneSeconds] {
    let thresholdAvailable = try hasThreshold(context, today: today)
    return runs.map { ZoneSeconds(day: activityDay($0), seconds: focusZoneSeconds($0, thresholdAvailable: thresholdAvailable)) }
}

public func zoneShift(runs: [ZoneSeconds], windowStart: Day, today: Day) -> ZoneShift? {
    guard windowStart <= today, let now = zoneShares(runs.filter { $0.day >= windowStart && $0.day <= today }) else { return nil }
    let previousStart = CalculationHistory.previousZonesStart(windowStart: windowStart, today: today)
    let hasFullPreviousPeriod = runs.contains { $0.day <= previousStart }
    let before = hasFullPreviousPeriod ? zoneShares(runs.filter { $0.day >= previousStart && $0.day < windowStart }) : nil
    return ZoneShift(now: now, before: before)
}

private func zoneShares(_ runs: [ZoneSeconds]) -> [Double]? {
    var totals = [Double](repeating: 0, count: ZoneShiftConstants.zoneCount)
    for run in runs {
        for (zone, seconds) in run.seconds.prefix(totals.count).enumerated() { totals[zone] += seconds }
    }
    let sum = totals.reduce(0, +)
    return sum > 0 ? totals.map { 100 * $0 / sum } : nil
}

extension ZoneShift {
    private typealias C = ZoneShiftConstants

    public var easyNow: Double { now.prefix(C.easyZones).reduce(0, +) }
    public var easyBefore: Double? { before.map { $0.prefix(C.easyZones).reduce(0, +) } }
    public var easyTrend: IndicatorTrend { trend(now: easyNow, before: easyBefore, higherIsBetter: true) }

    public func trend(zone index: Int) -> IndicatorTrend {
        trend(now: now[index], before: before?[index], higherIsBetter: index < C.easyZones)
    }

    private func trend(now: Double, before: Double?, higherIsBetter: Bool) -> IndicatorTrend {
        guard let before else { return .unknown }
        let change = now.rounded() - before.rounded()
        guard abs(change) >= C.minimumChange else { return .same }
        return (change > 0) == higherIsBetter ? .better : .worse
    }
}
