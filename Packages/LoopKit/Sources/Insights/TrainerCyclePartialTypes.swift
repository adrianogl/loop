import Foundation
import LoopCore

public enum TrainerCycleSuggestion: Codable, Sendable, Equatable {
    case peak(from: Double, to: Double)
    case focus(from: TrainerFocus, to: TrainerFocus)
}

public struct TrainerCycleChoice: Codable, Sendable, Equatable {
    public var week: Day
    public var suggestion: TrainerCycleSuggestion
    public var accepted: Bool
    public var from: Day?

    public init(week: Day, suggestion: TrainerCycleSuggestion, accepted: Bool, from: Day? = nil) {
        self.week = week
        self.suggestion = suggestion
        self.accepted = accepted
        self.from = from
    }
}

public struct TrainerCycleTrend: Sendable, Equatable {
    public var before: Double?
    public var now: Double

    public init(before: Double?, now: Double) {
        self.before = before
        self.now = now
    }

    public var change: Double? { before.map { now - $0 } }
}

public struct TrainerCyclePartial: Sendable, Equatable {
    public var week: Day
    public var number: Int
    public var weeks: Int
    public var focus: TrainerFocus
    public var volumeShare: Double
    public var quality: TrainerCycleCount
    public var hasVo2: Bool
    public var runs: TrainerCycleCount
    public var thresholdHeartRate: TrainerCycleTrend?
    public var predictionMeters: Double
    public var prediction: TrainerCycleTrend?
    public var readiness: TrainerCycleTrend?
    public var extraLightWeeks: Int
    public var suggestion: TrainerCycleSuggestion?
    public var choice: TrainerCycleChoice?
    public var startWeek: Int?
    public var nextReviewWeek: Int?

    public init(
        week: Day,
        number: Int,
        weeks: Int,
        focus: TrainerFocus,
        volumeShare: Double,
        quality: TrainerCycleCount,
        hasVo2: Bool,
        runs: TrainerCycleCount,
        thresholdHeartRate: TrainerCycleTrend? = nil,
        predictionMeters: Double,
        prediction: TrainerCycleTrend? = nil,
        readiness: TrainerCycleTrend? = nil,
        extraLightWeeks: Int,
        suggestion: TrainerCycleSuggestion? = nil,
        choice: TrainerCycleChoice? = nil,
        startWeek: Int? = nil,
        nextReviewWeek: Int? = nil
    ) {
        self.week = week
        self.number = number
        self.weeks = weeks
        self.focus = focus
        self.volumeShare = volumeShare
        self.quality = quality
        self.hasVo2 = hasVo2
        self.runs = runs
        self.thresholdHeartRate = thresholdHeartRate
        self.predictionMeters = predictionMeters
        self.prediction = prediction
        self.readiness = readiness
        self.extraLightWeeks = extraLightWeeks
        self.suggestion = suggestion
        self.choice = choice
        self.startWeek = startWeek
        self.nextReviewWeek = nextReviewWeek
    }

    public var isNextReviewComplete: Bool { nextReviewWeek == weeks }
}
