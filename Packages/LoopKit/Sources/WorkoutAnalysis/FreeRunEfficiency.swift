public func freeRunEfficiency(blocks: [WorkoutBlock], previous: [WorkoutOccurrence]) -> FreeRunEfficiency? {
    guard let current = efficiencyParts(blocks), current.heartRate > 0 else { return nil }
    let compared = previous.compactMap { occurrence in efficiency(occurrence.blocks).map { (occurrence, $0) } }
    guard !compared.isEmpty else { return nil }
    let reference = sortedMedian(compared.map(\.1).sorted())
    guard reference > 0 else { return nil }
    let ratio = current.speed / current.heartRate / reference - 1
    let distances = compared.map { pair in pair.0.blocks.reduce(0) { $0 + $1.distance } }
    return FreeRunEfficiency(
        comparisons: compared.count,
        ratio: ratio,
        trend: efficiencyTrend(ratio),
        shortestMeters: distances.min() ?? 0,
        longestMeters: distances.max() ?? 0,
        heartRate: Int(current.heartRate.rounded()),
        expectedHeartRate: Int((current.speed / reference).rounded())
    )
}

public func efficiencyTrend(_ ratio: Double) -> EfficiencyTrend {
    typealias C = FreeRunEfficiencyConstants
    if abs(ratio) <= C.stableShare + C.shareTolerance { return .stable }
    return ratio > 0 ? .moreEfficient : .lessEfficient
}
