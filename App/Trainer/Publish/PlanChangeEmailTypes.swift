import Foundation

enum PlanChangeKind: String, Codable, Sendable {
    case signals, dayAdjust, eve, postponeLong, adjustPlan, manualEdit, newPlan
}

struct PlanChangeWorkout: Codable, Equatable, Sendable {
    let title: String
    let summary: String?
    let km: Double?
    let pace: String?
}

struct PlanChangeDay: Codable, Equatable, Sendable {
    let day: String
    let before: PlanChangeWorkout?
    let after: PlanChangeWorkout?

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(day, forKey: .day)
        try container.encode(before, forKey: .before)
        try container.encode(after, forKey: .after)
    }
}

struct PlanChangeEmail: Codable, Equatable, Sendable {
    let eventId: String
    let occurredAt: String
    let kind: PlanChangeKind
    let reason: String
    let planLabel: String?
    let changes: [PlanChangeDay]
}

struct PlanChangePending: Codable, Equatable, Sendable {
    let email: PlanChangeEmail
    let queuedAt: Date
}
