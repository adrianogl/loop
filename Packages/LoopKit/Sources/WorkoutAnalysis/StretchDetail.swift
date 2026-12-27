import FITReader

private typealias C = StretchDetailConstants

public func stretchDetails(_ blocks: [WorkoutBlock], samples: [FITSample]) -> [StretchDetail?] {
    let ordered = samples.sorted { $0.t < $1.t }
    guard !ordered.isEmpty else { return blocks.map { _ in nil } }
    let starts = blocks.map { $0.laps.first?.startOffset }
    let windows = blocks.indices.map { index -> [FITSample] in
        guard let start = starts[index] else { return [] }
        let end = starts[(index + 1)...].lazy.compactMap { $0 }.first ?? .infinity
        return ordered.filter { $0.t >= start && $0.t < end }
    }
    return blocks.indices.map { index in
        guard !windows[index].isEmpty else { return nil }
        let followsPause = index > 0 && blocks[index - 1].kind == .recovery
        var detail = detail(blocks[index], window: windows[index], followsPause: followsPause)
        if index + 1 < blocks.count, blocks[index].kind != .recovery, blocks[index + 1].kind == .recovery {
            let rates = windows[index + 1].compactMap(\.heartRate)
            if rates.count > 1 { detail.pauseHeartRate = PauseHeartRate(from: rates[0], to: rates[rates.count - 1]) }
        }
        return detail
    }
}

private func detail(_ block: WorkoutBlock, window: [FITSample], followsPause: Bool) -> StretchDetail {
    let running = window.filter { ($0.speed ?? 0) >= AnalysisConstants.pauseMaximumSpeed }
    let cadence = average(running.compactMap(\.cadence).filter { $0 > 0 })
    let stride = cadence.flatMap { cadence in block.avgSpeed.map { $0 * C.secondsPerMinute / cadence } }
    var result = StretchDetail(cadence: cadence, strideMeters: stride, stanceMilliseconds: average(running.compactMap(\.stanceTime).filter { $0 > 0 }))
    guard block.seconds >= C.minimumCurveSeconds else { return result }
    let start = window[0].t + (followsPause ? C.startSeconds : 0)
    result.paces = curve(running.filter { $0.t >= start }.compactMap(\.speed)).map { AnalysisConstants.metersPerKilometer / $0 }
    result.heartRates = curve(window.compactMap { $0.heartRate.map(Double.init) })
    return result
}

private func curve(_ values: [Double]) -> [Double] {
    guard values.count >= C.minimumCurvePoints else { return [] }
    let count = min(C.curvePoints, values.count)
    return (0 ..< count).compactMap { point in
        average(Array(values[(point * values.count / count) ..< ((point + 1) * values.count / count)]))
    }
}

private func average(_ values: [Double]) -> Double? {
    values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
}
