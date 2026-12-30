import LoopCore

public struct ScoreExecutionFact: Sendable, Equatable, Codable {
    public var block: Int
    public var status: BlockStatus
    public var weight: Double
    public var credit: Double

    public init(block: Int, status: BlockStatus, weight: Double, credit: Double) {
        self.block = block
        self.status = status
        self.weight = weight
        self.credit = credit
    }
}

public struct ScoreIntentFact: Sendable, Equatable, Codable {
    public var block: Int
    public var heartRate: Int
    public var minimum: Int?
    public var maximum: Int?
    public var isInside: Bool
    public var weight: Double
    public var lossReason: ScoreReason

    public init(block: Int, heartRate: Int, minimum: Int?, maximum: Int?, isInside: Bool, weight: Double, lossReason: ScoreReason) {
        self.block = block
        self.heartRate = heartRate
        self.minimum = minimum
        self.maximum = maximum
        self.isInside = isInside
        self.weight = weight
        self.lossReason = lossReason
    }
}

public struct ScoreEfficiencyRun: Sendable, Equatable, Codable {
    public var activityId: Int64
    public var day: Day
    public var pace: Double
    public var heartRate: Double
    public var heartRateAtCurrentPace: Double

    public init(activityId: Int64, day: Day, pace: Double, heartRate: Double, heartRateAtCurrentPace: Double) {
        self.activityId = activityId
        self.day = day
        self.pace = pace
        self.heartRate = heartRate
        self.heartRateAtCurrentPace = heartRateAtCurrentPace
    }
}

public struct ScoreEfficiencyFact: Sendable, Equatable, Codable {
    public var pace: Double
    public var heartRate: Double
    public var usualHeartRate: Double
    public var zeroPointsHeartRate: Double
    public var fullPointsHeartRate: Double
    public var isWindAdjusted: Bool
    public var runs: [ScoreEfficiencyRun]

    public init(
        pace: Double, heartRate: Double, usualHeartRate: Double, zeroPointsHeartRate: Double, fullPointsHeartRate: Double, isWindAdjusted: Bool, runs: [ScoreEfficiencyRun]
    ) {
        self.pace = pace
        self.heartRate = heartRate
        self.usualHeartRate = usualHeartRate
        self.zeroPointsHeartRate = zeroPointsHeartRate
        self.fullPointsHeartRate = fullPointsHeartRate
        self.isWindAdjusted = isWindAdjusted
        self.runs = runs
    }
}

public struct ScoreRaceFact: Sendable, Equatable, Codable {
    public var targetPace: Double?
    public var pace: Double?
    public var kilometersNearStrategy: Int
    public var kilometers: Int

    public init(targetPace: Double?, pace: Double?, kilometersNearStrategy: Int, kilometers: Int) {
        self.targetPace = targetPace
        self.pace = pace
        self.kilometersNearStrategy = kilometersNearStrategy
        self.kilometers = kilometers
    }
}

public struct ScoreDetail: Sendable, Equatable, Codable {
    public var execution: [ScoreExecutionFact]
    public var intent: [ScoreIntentFact]
    public var efficiency: ScoreEfficiencyFact?
    public var race: ScoreRaceFact?

    public init(execution: [ScoreExecutionFact] = [], intent: [ScoreIntentFact] = [], efficiency: ScoreEfficiencyFact? = nil, race: ScoreRaceFact? = nil) {
        self.execution = execution
        self.intent = intent
        self.efficiency = efficiency
        self.race = race
    }
}
