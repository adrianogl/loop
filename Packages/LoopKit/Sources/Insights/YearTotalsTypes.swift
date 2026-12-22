import LoopCore

public struct YearTotals: Sendable, Equatable {
    public var runKm: Double
    public var runs: Int
    public var runSeconds: Double
    public var strengthDays: [Int64: Day]
    public var strengthSeconds: Double

    public init(runKm: Double = 0, runs: Int = 0, runSeconds: Double = 0, strengthDays: [Int64: Day] = [:], strengthSeconds: Double = 0) {
        self.runKm = runKm
        self.runs = runs
        self.runSeconds = runSeconds
        self.strengthDays = strengthDays
        self.strengthSeconds = strengthSeconds
    }
}
