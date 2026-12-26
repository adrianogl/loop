private typealias C = ThresholdRestConstants

public func thresholdRestSeconds(blockMeters: Double, extraSeconds: Double) -> Double {
    let seconds = blockMeters / C.metersPerKilometer * C.secondsPerKilometer
    return min(max(seconds, C.minimumSeconds) + extraSeconds, C.maximumSeconds)
}
