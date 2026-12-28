import CryptoKit
import Foundation
import GarminAPI
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerSendKind: String, Codable, CaseIterable {
    case run, strength
}

enum TrainerSendFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case run, strength, both

    var id: String { rawValue }

    var kinds: Set<TrainerSendKind> {
        switch self {
        case .run: [.run]
        case .strength: [.strength]
        case .both: [.run, .strength]
        }
    }
}

enum TrainerSendStatus: Equatable {
    case new, changed, current
}

enum TrainerSendDifference: Equatable {
    case none, content, localData, unknown
}

struct TrainerSendBasis: Codable, Equatable {
    var rank = 0
    var lastRun: Date?

    func isOlder(than other: TrainerSendBasis) -> Bool {
        guard rank == other.rank else { return rank < other.rank }
        return (lastRun ?? .distantPast) < (other.lastRun ?? .distantPast)
    }
}

struct TrainerSendSource: Codable, Equatable {
    let content: String
    let basis: TrainerSendBasis
    let device: String?
}

struct TrainerSentRecord: Codable, Equatable {
    let workoutId: Int64
    let signature: String
    let day: String
    let kind: TrainerSendKind
    var title: String?
    var courseId: String?
    var courseTargets: CourseAdjustment?
    var outsideApp: Bool?
    var source: TrainerSendSource?

    var isOutsideApp: Bool { outsideApp == true }
}

struct TrainerSendLedgerEntry: Codable, Equatable {
    let record: TrainerSentRecord?
    let updatedAt: Date
}

struct TrainerSendLedger: Codable, Equatable {
    var entries: [String: TrainerSendLedgerEntry] = [:]
    var orphans: [Int64] = []
    var attempts: [String: TrainerSendAttempt]?

    var updatedAt: Date? { entries.values.map(\.updatedAt).max() }
}

struct TrainerSendSettings: Codable, Equatable {
    var runFromTrainer = false
    var auto: TrainerSendFilter?
    var includesMFIT: Bool?

    var sendsMFIT: Bool { includesMFIT ?? false }
    var ignoredProviders: Set<String> { runFromTrainer ? [PlannedWorkouts.advisoryProvider] : [] }
}

struct TrainerSendItem: Identifiable, Equatable {
    let key: String
    let day: Day
    let kind: TrainerSendKind
    let title: String
    let payload: Data
    var runSteps: [PlannedRunStep] = []
    var strengthSeconds: Double?
    var isMFIT = false
    var courseId: String?
    var courseTargets: CourseAdjustment?
    var source: TrainerSendSource?

    var id: String { key }

    var signature: String {
        SHA256.hash(data: payload + Data((courseId ?? "").utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

struct TrainerSendFailure: Codable, Equatable {
    let at: Date
    let failed: Int
    let reason: String?
}
