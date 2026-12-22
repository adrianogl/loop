import FITReader

private typealias C = SessionEffortReviewConstants

func sessionEffortSlices(_ samples: [FITSample]) -> [SessionEffortSlice] {
    let ordered = samples.sorted { $0.t < $1.t }
    var result: [SessionEffortSlice] = []
    var x = 0.0
    var distance = ordered.first?.distance ?? 0
    for (sample, next) in zip(ordered, ordered.dropFirst()) {
        let interval = next.t - sample.t
        guard interval > 0 else { continue }
        let reached = max(distance, next.distance ?? distance + (sample.speed ?? 0) * interval)
        let seconds = min(interval, C.sampleGapCap)
        result.append(SessionEffortSlice(
            start: sample.t, x: x, seconds: interval > C.sampleGapCap && reached - distance >= interval * AnalysisConstants.pauseMaximumSpeed ? interval : seconds,
            distance: distance, meters: reached - distance, heartRate: sample.heartRate.flatMap { $0 > 0 ? $0 : nil }, moving: true
        ))
        x += result[result.count - 1].seconds
        distance = reached
    }
    return markingPauses(result)
}

private func markingPauses(_ slices: [SessionEffortSlice]) -> [SessionEffortSlice] {
    var result = slices
    var index = 0
    while index < slices.count {
        guard isSlow(slices[index]) else {
            index += 1
            continue
        }
        var end = index
        while end < slices.count, isSlow(slices[end]) { end += 1 }
        if slices[index..<end].reduce(0, { $0 + $1.seconds }) >= AnalysisConstants.pauseGapSeconds {
            for position in index..<end { result[position] = stopped(slices[position]) }
        }
        index = end
    }
    return result
}

private func isSlow(_ slice: SessionEffortSlice) -> Bool {
    slice.meters < slice.seconds * AnalysisConstants.pauseMaximumSpeed
}

private func stopped(_ slice: SessionEffortSlice) -> SessionEffortSlice {
    SessionEffortSlice(
        start: slice.start, x: slice.x, seconds: slice.seconds, distance: slice.distance, meters: slice.meters, heartRate: slice.heartRate, moving: false
    )
}

func pace(_ slices: [SessionEffortSlice]) -> Double? {
    let moving = slices.filter(\.moving)
    let meters = moving.reduce(0) { $0 + $1.meters }
    let seconds = moving.reduce(0) { $0 + $1.seconds }
    return meters > 0 && seconds > 0 ? seconds / meters * AnalysisConstants.metersPerKilometer : nil
}

func meanHeartRate(_ slices: [SessionEffortSlice]) -> Int? {
    let measured = slices.filter { $0.moving && $0.heartRate != nil }
    let seconds = measured.reduce(0) { $0 + $1.seconds }
    guard seconds > 0 else { return nil }
    return Int((measured.reduce(0) { $0 + Double($1.heartRate ?? 0) * $1.seconds } / seconds).rounded())
}

func start(_ slices: [SessionEffortSlice], origin: Double) -> Double {
    (slices.first?.x ?? origin) - origin
}

func end(_ slices: [SessionEffortSlice], origin: Double) -> Double {
    (slices.last.map { $0.x + $0.seconds } ?? origin) - origin
}

func heartRatePoints(_ slices: [SessionEffortSlice], origin: Double) -> [SessionEffortPoint] {
    slices.compactMap { slice in slice.heartRate.map { SessionEffortPoint(x: slice.x - origin, value: Double($0)) } }
}

func kilometerPoints(_ slices: [SessionEffortSlice], origin: Double) -> [SessionEffortPoint] {
    guard let from = slices.first?.distance else { return [] }
    let rows = Dictionary(grouping: slices) { Int(($0.distance - from) / AnalysisConstants.metersPerKilometer) }
    return rows.keys.sorted().compactMap { key in
        guard let row = rows[key], row.reduce(0, { $0 + $1.meters }) >= AnalysisConstants.minimumPartialSplit, let value = pace(row) else { return nil }
        return SessionEffortPoint(x: (start(row, origin: origin) + end(row, origin: origin)) / 2, value: value)
    }
}

func blockTrace(_ main: SessionEffortBlock, slices: [SessionEffortSlice], origin: Double) -> [SessionEffortPoint] {
    if main.block.distance >= AnalysisConstants.splitBlockMinimumDistance {
        let points = kilometerPoints(slices, origin: origin)
        if points.count > 1 { return points }
    }
    return [
        SessionEffortPoint(x: start(slices, origin: origin), value: main.paceSeconds),
        SessionEffortPoint(x: end(slices, origin: origin), value: main.paceSeconds),
    ]
}

func paceBand(_ target: StepTarget, from: Double, to: Double) -> SessionEffortBand? {
    guard case let .speed(low, high) = target, low > 0, high > 0 else { return nil }
    return SessionEffortBand(from: from, to: to, low: AnalysisConstants.metersPerKilometer / high, high: AnalysisConstants.metersPerKilometer / low)
}

func targetTime(_ mains: [SessionEffortBlock], slices: [SessionEffortSlice]) -> SessionEffortTargetTime? {
    var below = 0.0
    var inside = 0.0
    var above = 0.0
    for main in mains {
        guard let range = main.heartRateRange else { continue }
        for slice in slices where slice.moving && slice.start >= main.start && slice.start < main.end {
            guard let heartRate = slice.heartRate else { continue }
            if heartRate < range.low {
                below += slice.seconds
            } else if let high = range.high, heartRate > high {
                above += slice.seconds
            } else {
                inside += slice.seconds
            }
        }
    }
    let time = SessionEffortTargetTime(below: below, inside: inside, above: above)
    return time.total > 0 ? time : nil
}
