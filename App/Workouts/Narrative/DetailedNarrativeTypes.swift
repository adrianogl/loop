import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

struct DetailedNarrativeRequest: Equatable, Sendable {
    struct Block: Equatable, Sendable {
        let id: String
        let title: String
        let facts: [String]
        var parts: [String] = []
    }

    let facts: [String]
    let blocks: [Block]
}

struct DetailedNarrativeReply: Decodable, Equatable, Sendable {
    struct Section: Decodable, Equatable, Sendable {
        let part: String
        let text: String
    }

    struct Block: Decodable, Equatable, Sendable {
        let number: Int
        let texts: [String]
    }

    var topics: [SummaryTopic] = []
    var sections: [Section] = []
    var steps: [NarrativePart] = []
    var blocks: [Block]?
}

enum NarrativeSectionKind: String, Codable, CaseIterable, Sendable {
    case summary, workout, heartRate, worked, compared, context, goal, positive, next
}

struct NarrativePart: Codable, Equatable, Sendable {
    let title: String
    let text: String
}

struct NarrativeSection: Codable, Equatable, Sendable {
    let kind: NarrativeSectionKind
    var text = ""
    var steps: [NarrativePart] = []
}

struct DetailedNarrative: Codable, Equatable, Sendable {
    var summary: String?
    var blocks: [String: String]
    var topics: [SummaryTopic]?
    var sections: [NarrativeSection]?
    var parts: [String: [NarrativePart?]]?

    static let empty = DetailedNarrative(summary: nil, blocks: [:])
}

struct NarrativeNote: Equatable, Sendable {
    var title = ""
    let sentences: [String]
    var topics: [String] = []
}

struct NarrativeDrafts: Equatable, Sendable {
    var topics: [SummaryTopic] = []
    var sections: [NarrativeSection] = []
    var notes: [NarrativeSectionKind: [NarrativeNote]] = [:]
    var parts: [String: [NarrativePart]] = [:]
}

struct WrittenTopic: Equatable, Sendable {
    let topic: SummaryTopic
    let source: SummaryTopicSource
}

struct WrittenSummary: Equatable, Sendable {
    let activityId: Int64
    var gemini: [SummaryTopic]?
}

struct WrittenSection: Equatable, Sendable {
    let section: NarrativeSection
    let source: SummaryTopicSource
    var notes: [String] = []
    var steps: [NarrativePart] = []
    var isPartial = false

    var sources: [SummaryTopicSource] { isPartial || !notes.isEmpty || !steps.isEmpty ? [source, .app] : [source] }
}

struct WrittenPart: Equatable, Sendable {
    let part: NarrativePart
    let source: SummaryTopicSource
}

struct WrittenAnalysis: Equatable, Sendable {
    let topics: [WrittenTopic]
    let sections: [WrittenSection]
    let parts: [String: [WrittenPart]]
    let oldSummary: String?
    let oldBlocks: [String: String]
}

struct DetailedNarrativeSource {
    let analysis: DetailedAnalysis
    var blocks: [DetailedBlock]
    var climb: Double?
    var temperature: Double?
    var score: Int?
    var readiness: Int?
    var compared: [DetailedComparedRun] = []
    var averages: DetailedComparison?
    var longestGainKilometers: Double?
    var weekLoad: DetailedWeekLoad?
    var goals: [DetailedTimeGoal] = []
    var nextWorkout: String?
    var heartRateNotice: String?
    var effect: TrainingEffectData?
    var seconds: Double?
    var purpose: String?

    var workoutBlocks: [WorkoutBlock] { analysis.work?.blocks ?? [] }
}

struct DetailedComparedRun: Identifiable, Equatable {
    let activityId: Int64
    let day: Day
    let format: String
    let repeats: Int?
    let size: String?
    let kilometers: Double
    let pace: Double
    let heartRate: Double?
    let isOtherFormat: Bool
    var hasStrides = false

    var id: Int64 { activityId }
}

struct DetailedThird: Equatable {
    let first: Int
    let last: Int
    let pace: Double
    let heartRate: Int?

    var count: Int { last - first + 1 }
}

enum DetailedAdvice: Equatable {
    case holdFirst, startEasier, keepPacing
}

struct DetailedTimeGoal: Equatable {
    let kilometers: Double
    let pace: Double

    var seconds: Double { kilometers * pace }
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
