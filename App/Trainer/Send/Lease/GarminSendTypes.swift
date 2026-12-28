import Foundation

enum GarminSendMode: Equatable {
    case reserved, phoneOnly
}

enum GarminSendOutcome<Value> {
    case done(Value)
    case busy
    case unavailable
    case phoneOnly

    var value: Value? {
        if case .done(let value) = self { value } else { nil }
    }
}

enum SendLeaseReply: Equatable {
    case granted(takenOver: Bool)
    case denied
    case unsupported
    case failed
}

struct SendLeaseBody: Encodable {
    let name: String
    let holder: String
    let ttlSeconds: Int
    let renew: Bool
}

struct SendLeaseGrant: Decodable {
    let granted: Bool
    let takenOver: Bool
}

struct TrainerSendAttempt: Codable, Equatable {
    let day: String
    let title: String
    let signature: String
    let kind: TrainerSendKind
    let startedAt: Date
    let existing: [Int64]
    var source: TrainerSendSource?
    var created: Int64?
}
