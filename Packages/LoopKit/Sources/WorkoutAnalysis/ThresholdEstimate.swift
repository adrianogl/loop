import FITReader
import Foundation
import Storage

private typealias C = ThresholdEstimateConstants

public func estimateThresholdHeartRate(
    _ record: ActivityRecord, samples: [FITSample], raceGoalKms: [Double]
) -> Int? {
    guard classifyRun(record, longGoalKm: nil, raceGoalKms: raceGoalKms) == .tempo,
          !isMarathonPaceByName(record),
          let data = record.structureData,
          let structure = try? JSONDecoder().decode(WorkoutStructure.self, from: data),
          hasPrescription(structure),
          !isVO2ByName(record, structure: structure)
    else { return nil }
    let blocks = buildBlocks(structure, zones: nil)
    guard workPace(blocks: blocks) != nil else { return nil }
    return estimateThresholdHeartRate(blocks: blocks, samples: samples)
}

public func estimateThresholdHeartRate(blocks: [WorkoutBlock], samples: [FITSample]) -> Int? {
    let samples = withoutCadenceLock(samples, blocks: blocks)
    let spans = activeSpans(blocks)
    guard let longest = spans.max(by: { $0.seconds < $1.seconds }) else { return nil }
    if longest.seconds >= C.continuousMinimumSeconds, !hasPause(in: samples, span: longest.range) {
        return mean(heartRates(in: samples, from: (longest.range.lowerBound + longest.range.upperBound) / 2, to: longest.range.upperBound))
    }
    return fractionedHeartRate(spans, samples: samples)
}

private func fractionedHeartRate(_ spans: [BlockSpan], samples: [FITSample]) -> Int? {
    let rests = zip(spans, spans.dropFirst()).map { previous, next in
        (seconds: next.range.lowerBound - previous.range.upperBound, previousMeters: previous.block.distance)
    }
    let used = spans.suffix(C.fractionedLastBlocks)
    guard let longestRest = rests.map(\.seconds).max(),
          rests.allSatisfy({ rest in
              rest.seconds <= thresholdRestSeconds(blockMeters: rest.previousMeters, extraSeconds: ThresholdRestConstants.extraSeconds)
                  + C.restToleranceSeconds
          }),
          !used.contains(where: { hasPause(in: samples, span: $0.range) })
    else { return nil }
    let isShortRest = longestRest <= C.shortRestSeconds + C.restToleranceSeconds
    let warmup = isShortRest ? C.blockWarmupSeconds : C.longRestBlockWarmupSeconds
    return mean(used.flatMap { heartRates(in: samples, from: $0.range.lowerBound + warmup, to: $0.range.upperBound) })
}

public func sustainedMaxHeartRate(_ record: ActivityRecord, samples: [FITSample]) -> Int? {
    guard let data = record.structureData,
          let structure = try? JSONDecoder().decode(WorkoutStructure.self, from: data),
          hasPrescription(structure)
    else { return sustainedMaxHeartRate(samples) }
    return sustainedMaxHeartRate(withoutCadenceLock(samples, blocks: buildBlocks(structure, zones: nil)))
}

public func sustainedMaxHeartRate(_ samples: [FITSample]) -> Int? {
    let points = samples.compactMap { sample in sample.heartRate.map { (t: sample.t, heartRate: $0) } }.sorted { $0.t < $1.t }
    var best: Int?
    for start in points.indices {
        var lowest = points[start].heartRate
        var end = start + 1
        while end < points.count, points[end].t - points[end - 1].t <= C.maximumSampleGapSeconds {
            lowest = min(lowest, points[end].heartRate)
            if points[end].t - points[start].t >= C.sustainedSeconds {
                best = max(best ?? lowest, lowest)
                break
            }
            end += 1
        }
    }
    return best
}

private func heartRates(in samples: [FITSample], from start: Double, to end: Double) -> [Int] {
    samples.filter { $0.t >= start && $0.t < end }.compactMap(\.heartRate)
}

private func mean(_ values: [Int]) -> Int? {
    guard values.count >= C.minimumHeartRateSamples else { return nil }
    return Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
}

private func hasPause(in samples: [FITSample], span: ClosedRange<Double>) -> Bool {
    let points = samples.filter { span.contains($0.t) }.compactMap { sample in sample.distance.map { (t: sample.t, distance: $0) } }
    var slowSeconds = 0.0
    for (previous, point) in zip(points, points.dropFirst()) {
        let interval = point.t - previous.t
        guard interval > 0 else { continue }
        if point.distance - previous.distance < interval * AnalysisConstants.pauseMaximumSpeed {
            slowSeconds += interval
            if slowSeconds > C.continuousMaximumPauseSeconds { return true }
        } else {
            slowSeconds = 0
        }
    }
    return false
}
