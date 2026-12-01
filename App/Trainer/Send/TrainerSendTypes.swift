import CryptoKit
import Foundation
import GarminAPI
import Insights
import TrainingCore
import WorkoutAnalysis

enum TrainerSendKind: String, Codable, CaseIterable {
    case run, strength
}

enum TrainerSendFilter: String, Codable, CaseIterable, Identifiable {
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

struct TrainerSentRecord: Codable, Equatable {
    let workoutId: Int64
    let signature: String
    let day: String
    let kind: TrainerSendKind
    var dayAdjust: DayAdjustEntries?
    var heatShare: Double?
    var title: String?
    var courseId: String?
    var courseTargets: CourseAdjustment?
}

struct TrainerSendLedgerEntry: Codable, Equatable {
    let record: TrainerSentRecord?
    let updatedAt: Date
}

struct TrainerSendLedger: Codable, Equatable {
    var entries: [String: TrainerSendLedgerEntry] = [:]
    var orphans: [Int64] = []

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
    var dayAdjust: DayAdjustEntries?
    var dayAdjustSeconds: Int?
    var heatShare: Double?
    var planSignature: String?
    var courseId: String?
    var courseTargets: CourseAdjustment?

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
