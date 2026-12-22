import LoopCore
import FITReader

public func kilometerSplits(_ samples: [FITSample], zones: HeartRateZones?) -> [WorkoutBlock] {
    let points = trackPoints(samples)
    guard let first = points.first else { return [] }
    return split(points, start: first.t, kind: .active, prescribed: nil, zones: zones)
}

public func kilometerSplits(of blocks: [WorkoutBlock], samples: [FITSample], zones: HeartRateZones?) -> BlockKilometers {
    let points = trackPoints(samples)
    var result: BlockKilometers = [:]
    for (position, block) in blocks.enumerated() where opensInKilometers(block) {
        guard let firstLap = block.laps.first else { continue }
        let end = blocks[(position + 1)...].lazy.compactMap { $0.laps.first?.startOffset }.first ?? .infinity
        let window = points.filter { $0.t >= firstLap.startOffset && $0.t <= end }
        let rows = hasKilometerLaps(block) ? lapRows(block, points: window, zones: zones)
            : split(window, start: firstLap.startOffset, kind: block.kind, prescribed: block.prescribed, zones: zones)
        if !rows.isEmpty { result[position] = rows }
    }
    return result
}

private func opensInKilometers(_ block: WorkoutBlock) -> Bool {
    block.distance >= AnalysisConstants.splitBlockMinimumDistance || block.seconds >= AnalysisConstants.splitBlockMinimumSeconds
}

func hasKilometerLaps(_ block: WorkoutBlock) -> Bool {
    let kilometer = AnalysisConstants.metersPerKilometer
    let tolerance = AnalysisConstants.kilometerLapTolerance
    guard block.laps.count > 1, let last = block.laps.last, last.distance < kilometer + tolerance else { return false }
    return block.laps.allSatisfy { $0.timerSeconds > 0 } && block.laps.dropLast().allSatisfy { abs($0.distance - kilometer) < tolerance }
}

private func lapRows(_ block: WorkoutBlock, points: [TrackPoint], zones: HeartRateZones?) -> [WorkoutBlock] {
    var elevation = ElevationCounter()
    return block.laps.enumerated().compactMap { index, lap in
        let end = index + 1 < block.laps.count ? block.laps[index + 1].startOffset : .infinity
        let window = points.filter { $0.t >= lap.startOffset && $0.t < end }
        elevation.restart()
        window.forEach { elevation.add($0.altitude) }
        guard lap.distance >= AnalysisConstants.minimumPartialSplit else { return nil }
        return kilometer(
            ordinal: index + 1, kind: block.kind, start: lap.startOffset, seconds: lap.timerSeconds, distance: lap.distance,
            heartRates: window.compactMap(\.heartRate), average: lap.avgHeartRate, elevation: elevation, prescribed: block.prescribed, zones: zones
        )
    }
}

private func trackPoints(_ samples: [FITSample]) -> [TrackPoint] {
    var integrated = 0.0
    var previous: FITSample?
    return samples.sorted { $0.t < $1.t }.map { sample in
        if let previous, let speed = previous.speed {
            integrated += speed * max(0, sample.t - previous.t)
        }
        previous = sample
        return TrackPoint(t: sample.t, distance: sample.distance ?? integrated, heartRate: sample.heartRate, altitude: sample.altitude)
    }
}

private func split(_ points: [TrackPoint], start: Double, kind: BlockKind, prescribed: PrescribedStep?, zones: HeartRateZones?) -> [WorkoutBlock] {
    guard let first = points.first, let last = points.last else { return [] }
    var rows: [WorkoutBlock] = []
    var startTime = start
    var startDistance = first.distance
    var previousTime = start
    var previousDistance = first.distance
    var seconds = 0.0
    var heartRates: [Int] = []
    var elevation = ElevationCounter()
    func close(at point: TrackPoint) {
        rows.append(kilometer(
            ordinal: rows.count + 1,
            kind: kind,
            start: startTime,
            seconds: seconds,
            distance: point.distance - startDistance,
            heartRates: heartRates,
            elevation: elevation,
            prescribed: prescribed,
            zones: zones
        ))
    }
    for point in points {
        let interval = point.t - previousTime
        if !isPause(interval: interval, distance: point.distance - previousDistance) { seconds += max(0, interval) }
        previousTime = point.t
        previousDistance = point.distance
        if let heartRate = point.heartRate { heartRates.append(heartRate) }
        elevation.add(point.altitude)
        guard point.distance - startDistance >= AnalysisConstants.kilometerSplitDistance else { continue }
        close(at: point)
        startTime = point.t
        startDistance = point.distance
        seconds = 0
        heartRates = []
        elevation.restart()
    }
    if last.distance - startDistance >= AnalysisConstants.minimumPartialSplit {
        close(at: last)
    }
    return rows
}

private func isPause(interval: Double, distance: Double) -> Bool {
    interval > AnalysisConstants.pauseGapSeconds && distance < interval * AnalysisConstants.pauseMaximumSpeed
}

private func kilometer(
    ordinal: Int,
    kind: BlockKind,
    start: Double,
    seconds: Double,
    distance: Double,
    heartRates: [Int],
    average lapAverage: Int? = nil,
    elevation: ElevationCounter,
    prescribed: PrescribedStep?,
    zones: HeartRateZones?
) -> WorkoutBlock {
    let speed = seconds > 0 ? distance / seconds : nil
    let average = lapAverage ?? (heartRates.isEmpty ? nil : Int((Double(heartRates.reduce(0, +)) / Double(heartRates.count)).rounded()))
    let maximum = heartRates.max()
    let lap = LapSummary(
        startOffset: start, timerSeconds: seconds, distance: distance, avgSpeed: speed, avgHeartRate: average, maxHeartRate: maximum,
        climb: elevation.hasData ? elevation.climb : nil, descent: elevation.hasData ? elevation.descent : nil
    )
    return WorkoutBlock(
        kind: kind,
        ordinal: ordinal,
        label: "\(AnalysisConstants.kilometerLabel) \(ordinal)",
        prescribed: prescribed,
        laps: [lap],
        seconds: seconds,
        distance: distance,
        avgSpeed: speed,
        avgHeartRate: average,
        maxHeartRate: maximum,
        dominantZone: average.flatMap { zone(of: $0, zones: zones) },
        status: prescribed.map { targetStatus($0.target, avgSpeed: speed, avgHeartRate: average, zones: zones) } ?? .noTarget
    )
}
