import LoopCore
import FITReader
import Foundation
import WorkoutAnalysis

enum BlockBarScale {
    static func bars(_ blocks: [WorkoutBlock], zones: HeartRateZones?) -> [BlockBar] {
        let free = blocks.filter { band($0, zones: zones) == nil }
        let domains = Dictionary(grouping: free, by: metric).mapValues { items in
            domain(items.flatMap { [value($0), flatSpeed($0)].compactMap { $0 } })
        }
        return blocks.map { block in
            let metric = metric(block)
            let band = band(block, zones: zones)
            return bar(metric, band: band, value: value(block), flat: metric == .speed ? flatSpeed(block) : nil, domain: band.map(centered) ?? domains[metric] ?? 0...1)
        }
    }

    static func speedBar(target: StepTarget?, speed: Double?) -> BlockBar? {
        guard case let .speed(low, high)? = target, let band = ordered(low, high) else { return nil }
        return bar(.speed, band: band, value: speed, flat: nil, domain: centered(band))
    }

    private static func bar(_ metric: BlockMetric, band: ClosedRange<Double>?, value: Double?, flat: Double?, domain: ClosedRange<Double>) -> BlockBar {
        BlockBar(
            metric: metric,
            band: band.map { position($0.lowerBound, in: domain)...position($0.upperBound, in: domain) },
            actual: value.map { position($0, in: domain) },
            flat: flat.map { position($0, in: domain) }
        )
    }

    private static func centered(_ band: ClosedRange<Double>) -> ClosedRange<Double> {
        let center = (band.lowerBound + band.upperBound) / 2
        let half = max((band.upperBound - band.lowerBound) / 2, center * WorkoutDetailConstants.minimumBandRatio) / WorkoutDetailConstants.bandShare
        return (center - half)...(center + half)
    }

    private static func metric(_ block: WorkoutBlock) -> BlockMetric {
        switch block.prescribed?.target {
        case .heartRateBpm, .heartRatePercentMax, .heartRateZone: .heartRate
        default: .speed
        }
    }

    private static func band(_ block: WorkoutBlock, zones: HeartRateZones?) -> ClosedRange<Double>? {
        switch block.prescribed?.target {
        case let .speed(low, high):
            return ordered(low, high)
        case let .heartRateBpm(low, high):
            return ordered(Double(low), Double(high))
        case let .heartRatePercentMax(low, high):
            guard let max = zones?.maxHeartRate else { return nil }
            return ordered(Double(low * max) / 100, Double(high * max) / 100)
        case let .heartRateZone(number):
            guard let floors = zones?.floors, number >= 1, number <= floors.count else { return nil }
            let upper = number < floors.count ? Double(floors[number] - 1) : Double(zones?.maxHeartRate ?? floors[number - 1])
            return ordered(Double(floors[number - 1]), upper)
        default:
            return nil
        }
    }

    private static func value(_ block: WorkoutBlock) -> Double? {
        switch metric(block) {
        case .speed: block.avgSpeed
        case .heartRate: block.avgHeartRate.map(Double.init)
        }
    }

    static func flatSpeed(_ block: WorkoutBlock) -> Double? {
        guard block.laps.count == 1, let lap = block.laps.first, hasElevation(lap), lap.distance > 0, lap.timerSeconds > 0,
              let flat = flatPace(lap) else { return nil }
        let speed = lap.avgSpeed ?? lap.distance / lap.timerSeconds
        guard speed > 0, abs(flat - WorkoutConstants.metersPerKilometer / speed) >= WorkoutDetailConstants.flatMinimumGap else { return nil }
        return WorkoutConstants.metersPerKilometer / flat
    }

    private static func ordered(_ a: Double, _ b: Double) -> ClosedRange<Double>? {
        guard a > 0, b > 0 else { return nil }
        return min(a, b)...max(a, b)
    }

    private static func domain(_ values: [Double]) -> ClosedRange<Double> {
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let span = max(high - low, high * WorkoutDetailConstants.minimumSpanRatio)
        let padding = span * WorkoutDetailConstants.barDomainPadding
        return (low - padding)...(low + span + padding)
    }

    private static func position(_ value: Double, in domain: ClosedRange<Double>) -> Double {
        min(1, max(0, (value - domain.lowerBound) / (domain.upperBound - domain.lowerBound)))
    }
}
