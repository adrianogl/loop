import Foundation
import Insights
import LoopCore

enum WeeklyPublishTrigger: String, Codable, Equatable {
    case long, run, time, manual
}

struct WeeklyPublishDecision: Equatable {
    let closedStart: Day
    let nextStart: Day
    let trigger: WeeklyPublishTrigger
}

struct WeeklyPublishLastRun: Equatable {
    let day: Day
    let isLong: Bool
    let postponed: Bool
}

struct WeeklyPublishAnchor: Equatable {
    let day: Day
    let isRun: Bool
    let isLong: Bool
    let postponed: Bool
}

struct WeeklyPendingEmail: Codable, Equatable {
    let week: String
    let closed: String
    let trigger: WeeklyPublishTrigger
    let publishedAt: Date
    var body: Data?
    var textTries: Int?
}

struct WeeklyTextWaits: Equatable {
    var active = WeeklyPublishConstants.activeTextWait
    var background = WeeklyPublishConstants.backgroundTextWait
}

struct WeeklyPublishNotice: Equatable {
    let title: String
    let body: String
}

struct WeeklyPublishWatch: Equatable {
    let count: Int
    let runs: Int
    let strength: Int
    let from: Day
    let to: Day
}

struct WeeklyPublishInput {
    let closedStart: Day
    let nextStart: Day
    let trigger: WeeklyPublishTrigger
    let publishedAt: Date
    let report: WeeklyReport
    let closedIndex: Int?
    let planWeeks: Int?
    let closedDays: [WeeklyEmailClosedDay]
    let strengthDays: [WeeklyEmailStrengthDay]
    let analysis: [WeeklyReviewSection]
    let nextWeek: TrainerWeekInfo?
    let reason: String?
    let runs: [WeeklyEmailRun]
    let restDays: String?
    let strength: [WeeklyEmailSession]
    let watch: WeeklyPublishWatch?
    var weekScore: WeeklyEmailWeekScore? = nil
}

struct WeeklyClosedRun: Equatable {
    let day: Day
    let kilometers: Double
    let paceSeconds: Double?
    let heartRate: Int?
    let score: Int?
}

struct WeeklyStrengthPlanned: Equatable {
    let day: Day
    let source: TrainerStrengthSource
    let title: String
}

struct WeeklyStrengthActivity: Equatable {
    let day: Day
    let seconds: Double?
    let heartRate: Int?
    var activityId: Int64?
}

struct WeeklyClosedFacts {
    let runs: [WeeklyClosedRun]
    let strength: [WeeklyStrengthActivity]
    let recovery: WeeklyReviewRecovery
}

struct WeeklyNextSession: Equatable {
    let day: Day
    let source: TrainerStrengthSource
    let title: String
    let minutes: Int?
    let exercises: [String]
}

struct TrainerWeekInfo: Equatable {
    let index: Int?
    let totalKm: Double
    let phase: String?
}

struct WeeklyEmailCount: Codable, Equatable {
    let done: Int
    let planned: Int
}

struct WeeklyEmailWeekScore: Codable, Equatable {
    let score: Int
    let headline: String
    let aboveExpected: Bool
    let execution: Int?
    let volume: Int?
    let strength: WeeklyEmailCount?
    let sleepMinutes: Int?
    let history: [Int]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(score, forKey: .score)
        try c.encode(headline, forKey: .headline)
        try c.encode(aboveExpected, forKey: .aboveExpected)
        try c.encode(execution, forKey: .execution)
        try c.encode(volume, forKey: .volume)
        try c.encode(strength, forKey: .strength)
        try c.encode(sleepMinutes, forKey: .sleepMinutes)
        try c.encode(history, forKey: .history)
    }

    private enum CodingKeys: String, CodingKey {
        case score, headline, aboveExpected, execution, volume, strength, sleepMinutes, history
    }
}

struct WeeklyEmailLong: Codable, Equatable {
    let doneKm: Double
    let plannedKm: Double
}

struct WeeklyEmailClosed: Codable, Equatable {
    let label: String
    let doneKm: Double
    let plannedKm: Double?
    let percent: Int?
    let runs: Int
    let plannedRuns: Int?
    let quality: WeeklyEmailCount?
    let long: WeeklyEmailLong?
    let bestScore: Int?
    let strength: Int
    let days: [WeeklyEmailClosedDay]
    let strengthDays: [WeeklyEmailStrengthDay]
    let strengthSummary: String?
    var weekScore: WeeklyEmailWeekScore? = nil

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(label, forKey: .label)
        try c.encode(doneKm, forKey: .doneKm)
        try c.encode(plannedKm, forKey: .plannedKm)
        try c.encode(percent, forKey: .percent)
        try c.encode(runs, forKey: .runs)
        try c.encode(plannedRuns, forKey: .plannedRuns)
        try c.encode(quality, forKey: .quality)
        try c.encode(long, forKey: .long)
        try c.encode(bestScore, forKey: .bestScore)
        try c.encode(strength, forKey: .strength)
        try c.encode(days, forKey: .days)
        try c.encode(strengthDays, forKey: .strengthDays)
        try c.encode(strengthSummary, forKey: .strengthSummary)
        try c.encodeIfPresent(weekScore, forKey: .weekScore)
    }

    private enum CodingKeys: String, CodingKey {
        case label, doneKm, plannedKm, percent, runs, plannedRuns, quality, long, bestScore, strength, days, strengthDays, strengthSummary, weekScore
    }
}

struct WeeklyEmailEntry: Codable, Equatable {
    let title: String
    let detail: String?

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(title, forKey: .title)
        try c.encode(detail, forKey: .detail)
    }

    private enum CodingKeys: String, CodingKey {
        case title, detail
    }
}

struct WeeklyEmailClosedDay: Codable, Equatable {
    let day: String
    let weekday: String
    let planned: WeeklyEmailEntry?
    let done: WeeklyEmailEntry?
    let score: Int?
    let status: WeeklyReviewStatus

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(day, forKey: .day)
        try c.encode(weekday, forKey: .weekday)
        try c.encode(planned, forKey: .planned)
        try c.encode(done, forKey: .done)
        try c.encode(score, forKey: .score)
        try c.encode(status, forKey: .status)
    }

    private enum CodingKeys: String, CodingKey {
        case day, weekday, planned, done, score, status
    }
}

struct WeeklyEmailStrengthDay: Codable, Equatable {
    let day: String
    let weekday: String
    let source: String
    let title: String
    let done: String?
    let upcoming: Bool

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(day, forKey: .day)
        try c.encode(weekday, forKey: .weekday)
        try c.encode(source, forKey: .source)
        try c.encode(title, forKey: .title)
        try c.encode(done, forKey: .done)
        try c.encode(upcoming, forKey: .upcoming)
    }

    private enum CodingKeys: String, CodingKey {
        case day, weekday, source, title, done, upcoming
    }
}

struct WeeklyEmailSection: Codable, Equatable {
    let title: String
    let text: String
}

struct WeeklyEmailStep: Codable, Equatable {
    let text: String
    let zone: String?

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(text, forKey: .text)
        try c.encode(zone, forKey: .zone)
    }

    private enum CodingKeys: String, CodingKey {
        case text, zone
    }
}

struct WeeklyEmailRun: Codable, Equatable {
    let day: String
    let weekday: String
    let title: String
    let steps: [WeeklyEmailStep]
}

struct WeeklyEmailSession: Codable, Equatable {
    let day: String
    let weekday: String
    let title: String
    let source: String
    let minutes: Int?
    let exercises: [String]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(day, forKey: .day)
        try c.encode(weekday, forKey: .weekday)
        try c.encode(title, forKey: .title)
        try c.encode(source, forKey: .source)
        try c.encode(minutes, forKey: .minutes)
        try c.encode(exercises, forKey: .exercises)
    }

    private enum CodingKeys: String, CodingKey {
        case day, weekday, title, source, minutes, exercises
    }
}

struct WeeklyEmailNext: Codable, Equatable {
    let label: String
    let totalKm: Double?
    let phase: String?
    let reason: String?
    let runs: [WeeklyEmailRun]
    let restDays: String?
    let strength: [WeeklyEmailSession]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(label, forKey: .label)
        try c.encode(totalKm, forKey: .totalKm)
        try c.encode(phase, forKey: .phase)
        try c.encode(reason, forKey: .reason)
        try c.encode(runs, forKey: .runs)
        try c.encode(restDays, forKey: .restDays)
        try c.encode(strength, forKey: .strength)
    }

    private enum CodingKeys: String, CodingKey {
        case label, totalKm, phase, reason, runs, restDays, strength
    }
}

struct WeeklyEmailWatch: Codable, Equatable {
    let count: Int
    let runs: Int
    let strength: Int
    let from: String
    let to: String
}

struct WeeklyEmailPayload: Codable, Equatable {
    let version: Int
    let weekStart: String
    let publishedAt: String
    let trigger: WeeklyPublishTrigger
    let closed: WeeklyEmailClosed
    let analysis: [WeeklyEmailSection]
    let next: WeeklyEmailNext
    let watch: WeeklyEmailWatch?

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(weekStart, forKey: .weekStart)
        try c.encode(publishedAt, forKey: .publishedAt)
        try c.encode(trigger, forKey: .trigger)
        try c.encode(closed, forKey: .closed)
        try c.encode(analysis, forKey: .analysis)
        try c.encode(next, forKey: .next)
        try c.encode(watch, forKey: .watch)
    }

    private enum CodingKeys: String, CodingKey {
        case version, weekStart, publishedAt, trigger, closed, analysis, next, watch
    }
}

enum WeeklyEmailOutcome: Equatable {
    case done, retry, drop, unverified, disabled, unauthorized
}

struct WeeklyEmailResponse: Decodable {
    let sent: Bool?
    let reason: String?
}
