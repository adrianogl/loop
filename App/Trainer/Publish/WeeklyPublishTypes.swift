import Foundation
import TrainingCore

enum WeeklyPublishTrigger: String, Codable, Equatable {
    case long, time
}

struct WeeklyPublishDecision: Equatable {
    let closedStart: Day
    let nextStart: Day
    let trigger: WeeklyPublishTrigger
}

struct WeeklyPendingEmail: Codable, Equatable {
    let week: String
    let closed: String
    let trigger: WeeklyPublishTrigger
    let publishedAt: Date
    var body: Data?
}

struct WeeklyPublishNotice: Equatable {
    let title: String
    let body: String
}

struct WeeklyPublishWatch: Equatable {
    let count: Int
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
    let strengthDone: Int
    let nextWeek: TrainerWeekInfo?
    let reason: String?
    let runs: [Day: String]
    let strength: [Day: [String]]
    let watch: WeeklyPublishWatch?
}

struct TrainerWeekInfo: Equatable {
    let index: Int
    let totalKm: Double
    let phase: String?
}

struct WeeklyEmailCount: Encodable, Equatable {
    let done: Int
    let planned: Int
}

struct WeeklyEmailLong: Encodable, Equatable {
    let doneKm: Double
    let plannedKm: Double
}

struct WeeklyEmailClosed: Encodable, Equatable {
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
    }

    private enum CodingKeys: String, CodingKey {
        case label, doneKm, plannedKm, percent, runs, plannedRuns, quality, long, bestScore, strength
    }
}

struct WeeklyEmailDay: Encodable, Equatable {
    let day: String
    let weekday: String
    let run: String?
    let strength: [String]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(day, forKey: .day)
        try c.encode(weekday, forKey: .weekday)
        try c.encode(run, forKey: .run)
        try c.encode(strength, forKey: .strength)
    }

    private enum CodingKeys: String, CodingKey {
        case day, weekday, run, strength
    }
}

struct WeeklyEmailNext: Encodable, Equatable {
    let label: String
    let totalKm: Double?
    let phase: String?
    let reason: String?
    let days: [WeeklyEmailDay]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(label, forKey: .label)
        try c.encode(totalKm, forKey: .totalKm)
        try c.encode(phase, forKey: .phase)
        try c.encode(reason, forKey: .reason)
        try c.encode(days, forKey: .days)
    }

    private enum CodingKeys: String, CodingKey {
        case label, totalKm, phase, reason, days
    }
}

struct WeeklyEmailWatch: Encodable, Equatable {
    let count: Int
    let from: String
    let to: String
}

struct WeeklyEmailPayload: Encodable, Equatable {
    let version: Int
    let weekStart: String
    let publishedAt: String
    let trigger: WeeklyPublishTrigger
    let closed: WeeklyEmailClosed
    let analysis: String
    let next: WeeklyEmailNext
    let watch: WeeklyEmailWatch?
    let appUrl: String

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
        try c.encode(appUrl, forKey: .appUrl)
    }

    private enum CodingKeys: String, CodingKey {
        case version, weekStart, publishedAt, trigger, closed, analysis, next, watch, appUrl
    }
}

enum WeeklyEmailOutcome: Equatable {
    case done, retry, drop, unverified, disabled, unauthorized
}

struct WeeklyEmailResponse: Decodable {
    let sent: Bool?
    let reason: String?
}
