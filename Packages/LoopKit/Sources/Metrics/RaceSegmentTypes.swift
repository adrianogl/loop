public enum RacePhase: Sendable, Equatable, CaseIterable {
    case warmup, steady, finish
}

public struct RaceSegment: Sendable, Equatable {
    public var phase: RacePhase
    public var plans: [KmPlan]
    public var pace: Double
    public var elapsed: Double

    public init(phase: RacePhase, plans: [KmPlan], pace: Double, elapsed: Double) {
        self.phase = phase
        self.plans = plans
        self.pace = pace
        self.elapsed = elapsed
    }
}
