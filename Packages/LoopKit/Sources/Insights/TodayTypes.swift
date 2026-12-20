import Metrics
import Reports
import Storage
import LoopCore

public struct ReadinessSupport: Sendable, Equatable, Codable {
    public var hrvVsBaseline: Double?
    public var sleepScore: Int?
    public var acuteChronic: Double?
    public var stress: Int?
    public var bodyBattery: Int?

    public init(hrvVsBaseline: Double?, sleepScore: Int?, acuteChronic: Double?, stress: Int?, bodyBattery: Int? = nil) {
        self.hrvVsBaseline = hrvVsBaseline
        self.sleepScore = sleepScore
        self.acuteChronic = acuteChronic
        self.stress = stress
        self.bodyBattery = bodyBattery
    }
}

public enum ReadinessStage: String, Sendable, Codable {
    case waiting
    case preview
    case final
    case missingNight
    case unavailable
}

public struct ReadinessRawValue: Sendable, Equatable, Codable {
    public var today: Double?
    public var normal: Double?

    public init(today: Double?, normal: Double?) {
        self.today = today
        self.normal = normal
    }
}

public struct WeekVolume: Sendable, Equatable, Codable {
    public var perDay: [Day: Double]
    public var total: Double
    public var lastWeek: Double
    public var average4Weeks: Double
    public var recentWeeks: [WeekTotal]

    public init(perDay: [Day: Double], total: Double, lastWeek: Double, average4Weeks: Double, recentWeeks: [WeekTotal] = []) {
        self.perDay = perDay
        self.total = total
        self.lastWeek = lastWeek
        self.average4Weeks = average4Weeks
        self.recentWeeks = recentWeeks
    }
}

public struct WeekTotal: Sendable, Equatable, Codable {
    public var start: Day
    public var kilometers: Double

    public init(start: Day, kilometers: Double) {
        self.start = start
        self.kilometers = kilometers
    }
}

public struct TodaySummary: Sendable, Codable {
    public var readiness: ReadinessBreakdown?
    public var verdict: ReadinessVerdict?
    public var supporting: ReadinessSupport
    public var fitness: FitnessOutlook
    public var race: RaceOutlook
    public var raceCountdownDays: Int?
    public var racePriority: RacePriority?
    public var week: WeekVolume
    public var predictions: [Prediction]
    public var lastRunId: Int64?
    public var readinessRaw: [ReadinessComponent: ReadinessRawValue]
    public var readinessFromYesterday: Bool
    public var readinessMissingNight: Bool?
    public var readinessHistory: [ReadinessDayScore]?
    public var readinessStage: ReadinessStage?
    public var readinessPending: [ReadinessComponent]?

    public init(
        readiness: ReadinessBreakdown?,
        verdict: ReadinessVerdict?,
        supporting: ReadinessSupport,
        fitness: FitnessOutlook,
        race: RaceOutlook,
        raceCountdownDays: Int?,
        racePriority: RacePriority?,
        week: WeekVolume,
        predictions: [Prediction],
        lastRunId: Int64?,
        readinessRaw: [ReadinessComponent: ReadinessRawValue] = [:],
        readinessFromYesterday: Bool = false,
        readinessMissingNight: Bool? = nil,
        readinessHistory: [ReadinessDayScore]? = nil,
        readinessStage: ReadinessStage? = nil,
        readinessPending: [ReadinessComponent]? = nil
    ) {
        self.readinessStage = readinessStage
        self.readinessPending = readinessPending
        self.readinessMissingNight = readinessMissingNight
        self.readiness = readiness
        self.verdict = verdict
        self.supporting = supporting
        self.fitness = fitness
        self.race = race
        self.raceCountdownDays = raceCountdownDays
        self.racePriority = racePriority
        self.week = week
        self.predictions = predictions
        self.lastRunId = lastRunId
        self.readinessRaw = readinessRaw
        self.readinessFromYesterday = readinessFromYesterday
        self.readinessHistory = readinessHistory
    }
}

public struct ReadinessDayScore: Sendable, Codable, Equatable {
    public let day: Day
    public let score: Int?

    public init(day: Day, score: Int?) {
        self.day = day
        self.score = score
    }
}
