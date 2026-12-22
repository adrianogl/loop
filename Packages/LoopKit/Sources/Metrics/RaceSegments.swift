public func racePhase(index: Int, kms: Int) -> RacePhase {
    if index >= kms - RaceConstants.finishKms { return .finish }
    return index < RaceConstants.warmupKms ? .warmup : .steady
}

public func raceSegments(_ strategy: [KmPlan], distance: Double) -> [RaceSegment] {
    let kms = strategy.count
    var elapsed = 0.0
    return RacePhase.allCases.compactMap { phase in
        let plans = strategy.filter { racePhase(index: $0.index, kms: kms) == phase }
        let km = plans.reduce(0) { $0 + kmLength($1.index, kms: kms, distance: distance) / 1000 }
        guard km > 0 else { return nil }
        let seconds = plans.reduce(0) { $0 + $1.pace * kmLength($1.index, kms: kms, distance: distance) / 1000 }
        elapsed += seconds
        return RaceSegment(phase: phase, plans: plans, pace: seconds / km, elapsed: elapsed)
    }
}
