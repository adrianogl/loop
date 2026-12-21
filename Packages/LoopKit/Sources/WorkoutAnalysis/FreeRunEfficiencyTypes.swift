public enum EfficiencyTrend: String, Sendable, Codable {
    case moreEfficient, lessEfficient, stable
}

public struct FreeRunEfficiency: Sendable, Equatable, Codable {
    public var comparisons: Int
    public var ratio: Double
    public var trend: EfficiencyTrend
    public var shortestMeters: Double
    public var longestMeters: Double
    public var heartRate: Int
    public var expectedHeartRate: Int

    public init(comparisons: Int, ratio: Double, trend: EfficiencyTrend, shortestMeters: Double, longestMeters: Double, heartRate: Int, expectedHeartRate: Int) {
        self.comparisons = comparisons
        self.ratio = ratio
        self.trend = trend
        self.shortestMeters = shortestMeters
        self.longestMeters = longestMeters
        self.heartRate = heartRate
        self.expectedHeartRate = expectedHeartRate
    }

    public var percent: Int {
        Int((abs(ratio) * FreeRunEfficiencyConstants.percentScale).rounded())
    }

    public var heartRateDelta: Int {
        heartRate - expectedHeartRate
    }
}
