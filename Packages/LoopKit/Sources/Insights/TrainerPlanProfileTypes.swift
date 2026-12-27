import Foundation

public enum TrainerPlanCharacter: Sendable, Equatable {
    case light
    case balanced
    case volume
    case intensity
    case heavy
}

public struct TrainerPlanProfile: Sendable, Equatable {
    public var peakMeters: Double
    public var largestWeekMeters: Double
    public var averageMeters: Double
    public var qualityPerWeek: Double
    public var qualityWeeks: Int
    public var weeks: Int
    public var longMeters: Double
    public var longSeconds: Double
    public var volumeLevel: Int
    public var intensityLevel: Int
    public var longLevel: Int
    public var increaseLevel: Int
    public var character: TrainerPlanCharacter

    public var increaseShare: Double { averageMeters > 0 ? peakMeters / averageMeters - 1 : 0 }
}
