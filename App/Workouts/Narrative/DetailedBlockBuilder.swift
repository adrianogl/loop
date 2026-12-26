import FITReader
import WorkoutAnalysis

enum DetailedBlockBuilder {
    private typealias C = DetailedBlockConstants

    static func blocks(_ blocks: [WorkoutBlock]) -> [DetailedBlock] {
        let series = BlockSeriesBuilder.series(blocks).filter { $0.positions.contains { blocks[$0].distance > 0 } }
        let lastMain = series.flatMap(\.positions).max() ?? blocks.count
        let strides = blocks.indices.filter { blocks[$0].strides && blocks[$0].kind == .active && blocks[$0].distance > 0 }
        let warmup = blocks.indices.filter { blocks[$0].kind == .warmup && blocks[$0].distance > 0 }
        let cooldown = blocks.indices.filter { blocks[$0].kind == .cooldown && blocks[$0].distance > 0 }
        let early = strides.filter { $0 < lastMain }
        let late = strides.filter { $0 > lastMain }
        let entries = [easy(.warmup, warmup, strides: early, blocks: blocks)]
            + series.map { main($0, blocks: blocks) }
            + [easy(.strides, [], strides: late, blocks: blocks), easy(.cooldown, cooldown, strides: [], blocks: blocks)]
        return entries.compactMap { $0 }.enumerated().map { index, make in make(String(index + 1)) }
    }

    static func chart(_ block: DetailedBlock, metric: DetailedKilometerMetric) -> DetailedBlockChart {
        let values = block.reps.map { rep in metric == .pace ? rep.pace.map { -$0 } : rep.heartRate.map(Double.init) }
        let band = band(block.target, metric: metric)
        let known = values.compactMap { $0 } + [band?.lowerBound, band?.upperBound].compactMap { $0 }
        guard let low = known.min(), let high = known.max() else {
            return DetailedBlockChart(shares: values.map { _ in 0 }, band: nil)
        }
        let range = max(high - low, metric == .pace ? C.paceRange : C.heartRateRange)
        func share(_ value: Double) -> Double { 1 - (high - value) / range * (1 - C.minimumShare) }
        return DetailedBlockChart(shares: values.map { $0.map(share) ?? 0 }, band: band.map { share($0.lowerBound) ... share($0.upperBound) })
    }

    static func targetPace(_ target: StepTarget?) -> Double? {
        band(target, metric: .pace).map { -($0.lowerBound + $0.upperBound) / 2 }
    }

    private static func band(_ target: StepTarget?, metric: DetailedKilometerMetric) -> ClosedRange<Double>? {
        switch (target, metric) {
        case let (.speed(low, high), .pace) where low > 0 && high >= low:
            -(WorkoutConstants.metersPerKilometer / low) ... -(WorkoutConstants.metersPerKilometer / high)
        case let (.heartRateBpm(low, high), .heartRate) where high >= low:
            Double(low) ... Double(high)
        default:
            nil
        }
    }

    private static func main(_ series: BlockSeries, blocks: [WorkoutBlock]) -> ((String) -> DetailedBlock)? {
        let positions = series.positions
        let noun = BlockNaming.countedNoun(positions, blocks: blocks, plural: false)
        let plural = BlockNaming.countedNoun(positions, blocks: blocks, plural: true)
        let meters = positions.reduce(0) { $0 + blocks[$1].distance }
        let title = positions.count > 1
            ? series.size.map { String(format: C.seriesFormat, positions.count, $0) } ?? String(format: C.countFormat, positions.count, plural)
            : series.size ?? WorkoutFormat.blockDistance(meters)
        let reps = positions.enumerated().map { index, position in
            let block = blocks[position]
            return DetailedRep(
                id: index + 1, position: position, pace: pace([position], blocks: blocks), heartRate: block.avgHeartRate, isOnTarget: meetsTarget(block),
                status: block.status, laps: laps(block), dropsLastLap: block.laps.last.map { !isFull($0, in: block) } ?? false
            )
        }
        return { id in
            DetailedBlock(
                id: id, role: .series, title: title, size: series.size, noun: noun, pluralNoun: plural, meters: meters, pace: pace(positions, blocks: blocks),
                heartRate: heartRate(positions, blocks: blocks), target: series.target == .open ? nil : series.target, reps: reps, strides: nil
            )
        }
    }

    private static func isFull(_ lap: LapSummary, in block: WorkoutBlock) -> Bool {
        lap.distance > 0 && lap.timerSeconds > 0 && lap.distance >= (block.laps.map(\.distance).max() ?? 0) * C.fullLapShare
    }

    private static func laps(_ block: WorkoutBlock) -> [DetailedLap] {
        block.laps.filter { isFull($0, in: block) }.map { lap in
            let pace = lap.timerSeconds * WorkoutConstants.metersPerKilometer / lap.distance
            return DetailedLap(
                pace: pace, levelPace: flatPace(pace, distance: lap.distance, climb: lap.climb ?? 0, descent: lap.descent ?? 0),
                place: lapPlace(lap, pace: pace, target: block.prescribed?.target)
            )
        }
    }

    private static func lapPlace(_ lap: LapSummary, pace: Double, target: StepTarget?) -> DetailedTargetPlace? {
        if let band = band(target, metric: .pace) {
            return pace.rounded() < (-band.upperBound).rounded() ? .faster : pace.rounded() > (-band.lowerBound).rounded() ? .slower : .inside
        }
        guard let band = band(target, metric: .heartRate), let heartRate = lap.avgHeartRate.map(Double.init) else { return nil }
        return heartRate > band.upperBound ? .heartRateAbove : heartRate < band.lowerBound ? .heartRateBelow : .inside
    }

    private static func easy(_ role: DetailedBlockRole, _ positions: [Int], strides: [Int], blocks: [WorkoutBlock]) -> ((String) -> DetailedBlock)? {
        guard !positions.isEmpty || !strides.isEmpty else { return nil }
        let title = switch role {
        case .cooldown: BlockNamingConstants.sectionCooldown
        case .strides: C.stridesTitle
        default: BlockNamingConstants.sectionWarmup
        }
        let meters = positions.reduce(0) { $0 + blocks[$1].distance }
        let measured = positions.isEmpty ? strides : positions
        let stridesText = strides.first.map { first in
            String(format: C.seriesFormat, strides.count, blocks[first].prescribed.flatMap { BlockNaming.durationText($0.duration) } ?? WorkoutFormat.blockDistance(blocks[first].distance))
        }
        return { id in
            DetailedBlock(
                id: id, role: role, title: title, size: nil, noun: "", pluralNoun: "", meters: meters, pace: pace(measured, blocks: blocks),
                heartRate: heartRate(measured, blocks: blocks), target: nil, reps: [], strides: stridesText
            )
        }
    }

    private static func pace(_ positions: [Int], blocks: [WorkoutBlock]) -> Double? {
        let meters = positions.reduce(0) { $0 + blocks[$1].distance }
        let seconds = positions.reduce(0) { $0 + blocks[$1].seconds }
        return meters > 0 && seconds > 0 ? seconds * WorkoutConstants.metersPerKilometer / meters : nil
    }

    private static func heartRate(_ positions: [Int], blocks: [WorkoutBlock]) -> Int? {
        let measured = positions.map { blocks[$0] }.filter { $0.avgHeartRate != nil && $0.seconds > 0 }
        let seconds = measured.reduce(0) { $0 + $1.seconds }
        guard seconds > 0 else { return nil }
        return Int((measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / seconds).rounded())
    }
}
