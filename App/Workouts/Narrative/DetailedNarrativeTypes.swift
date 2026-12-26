import Foundation
import Insights
import WorkoutAnalysis

struct DetailedNarrativeRequest: Encodable, Equatable {
    struct Block: Encodable, Equatable {
        let id: String
        let title: String
        let facts: [String]
    }

    var kind = DetailedNarrativeConstants.kind
    var key = ""
    let facts: [String]
    let blocks: [Block]
    var backfill = false
}

struct DetailedNarrativeReply: Decodable, Equatable {
    struct Block: Decodable, Equatable {
        let id: String
        let text: String
    }

    let summary: String
    let blocks: [Block]
}

struct DetailedNarrativeFailure: Decodable {
    let error: String
}

struct DetailedNarrative: Codable, Equatable {
    var summary: String?
    var blocks: [String: String]

    static let empty = DetailedNarrative(summary: nil, blocks: [:])
}

struct DetailedNarrativeSource {
    let analysis: DetailedAnalysis
    var blocks: [DetailedBlock]
    var climb: Double?
    var temperature: Double?
    var score: Int?
    var readiness: Int?
    var previous: DetailedRunPoint?
    var longestGainKilometers: Double?
    var earlier: [DetailedEarlierRun] = []
    var weekLoad: DetailedWeekLoad?
    var goals: [DetailedTimeGoal] = []

    var workoutBlocks: [WorkoutBlock] { analysis.work?.blocks ?? [] }
}

struct DetailedEarlierRun: Equatable {
    let daysBefore: Int
    let format: String
    let pace: Double
    let isOtherFormat: Bool
}

struct DetailedTimeGoal: Equatable {
    let kilometers: Double
    let pace: Double
}

enum DetailedNarrativeOutcome: Equatable {
    case written(DetailedNarrativeReply)
    case dailyLimit, monthlyLimit, backfillLimit
    case inProgress, alreadyGenerated
    case unavailable, offline
    case failed, lost
}

enum DetailedNarrativeScope: String {
    case recent, backfill, all
}

struct DetailedNarrativeWait: Codable, Equatable {
    let until: Date
    let isLimit: Bool
}

enum DetailedNarrativePriority: Int, Comparable {
    case recent, opened, week

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct DetailedNarrativeJob: Equatable {
    let activityId: Int64
    let start: Date
    let priority: DetailedNarrativePriority

    func goesBefore(_ other: DetailedNarrativeJob) -> Bool {
        guard priority == other.priority else { return priority < other.priority }
        return priority == .opened || start > other.start
    }
}

enum DetailedNarrativeStatus: Equatable {
    case app, writing, limit
}
