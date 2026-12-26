import Foundation

enum GeminiUse: String, Codable, CaseIterable, Sendable {
    case conversation, workout, plan, closing

    var isText: Bool { self != .conversation }
}

enum GeminiThinking: String, Sendable {
    case low, medium
}

struct GeminiField: Equatable, Sendable {
    let name: String
    let schema: GeminiSchema
}

indirect enum GeminiSchema: Equatable, Sendable {
    case text
    case integer
    case choice([String])
    case list(GeminiSchema, min: Int, max: Int)
    case object([GeminiField])
}

struct GeminiPrompt: Equatable, Sendable {
    let instructions: String
    let input: String
    let schema: GeminiSchema
    var thinking = GeminiThinking.medium
    var maxOutputTokens = GeminiConstants.maxTextOutput
    var timeout = GeminiConstants.textTimeout
}

struct GeminiUsage: Decodable, Equatable, Sendable {
    var total_input_tokens: Int?
    var total_output_tokens: Int?
    var total_thought_tokens: Int?
    var total_tokens: Int?
}

struct GeminiInteraction: Decodable, Sendable {
    struct Step: Decodable, Sendable {
        struct Content: Decodable, Sendable {
            let type: String?
            let text: String?
        }

        let type: String?
        let content: [Content]?
    }

    let status: String?
    let steps: [Step]?
    let usage: GeminiUsage?
}

enum GeminiCharge: Equatable, Sendable {
    case none
    case measured(Int)
    case worstCase
}

enum GeminiCallResult: Equatable, Sendable {
    case text(String)
    case incomplete, invalid
    case rejectedKey, noCredit, busy, unavailable, refused
    case offline, lost
}

struct GeminiReply: Equatable, Sendable {
    let result: GeminiCallResult
    let charge: GeminiCharge
}

enum GeminiKeyCheck: Equatable, Sendable {
    case valid, rejected, noCredit, busy, unavailable, offline
}

enum GeminiPauseReason: String, Codable, Equatable, Sendable {
    case rejectedKey, noCredit, busy, unavailable
}

struct GeminiPause: Codable, Equatable, Sendable {
    let reason: GeminiPauseReason
    let until: Date
}

enum GeminiBlock: Equatable, Sendable {
    case off
    case paused(GeminiPauseReason)
    case conversationLimit, monthLimit, dayLimit, backfillLimit
    case inProgress, alreadyWritten

    var isLimit: Bool {
        switch self {
        case .conversationLimit, .monthLimit, .dayLimit, .backfillLimit: true
        case .off, .paused, .inProgress, .alreadyWritten: false
        }
    }
}

enum GeminiAnswer: Equatable, Sendable {
    case text(String)
    case blocked(GeminiBlock)
    case failed
    case offline, lost
}

struct GeminiLedgerRow: Codable, Equatable, Sendable {
    var count = 0
    var fresh = 0
    var micros = 0
    var estimated = 0

    private enum CodingKeys: String, CodingKey {
        case count = "c", fresh = "f", micros = "m", estimated = "e"
    }
}

struct GeminiReservation: Codable, Equatable, Sendable {
    let id: String
    let day: String
    let use: GeminiUse
    let micros: Int
    let at: Date
    let text: String?
    let isBackfill: Bool

    func goesBefore(_ other: GeminiReservation) -> Bool {
        at == other.at ? id < other.id : at < other.at
    }
}

struct GeminiTextClaim: Codable, Equatable, Sendable {
    var count: Int
    var at: Date
}

struct GeminiLedgerDocument: Codable, Equatable, Sendable {
    var rows: [String: GeminiLedgerRow] = [:]
    var open: [GeminiReservation] = []
    var texts: [String: GeminiTextClaim] = [:]
}

struct GeminiUseTotal: Equatable, Sendable {
    var count = 0
    var micros = 0
}

struct GeminiMonth: Equatable, Sendable {
    var uses: [GeminiUse: GeminiUseTotal] = [:]
    var freshToday = 0
    var estimated = 0

    var micros: Int { uses.values.reduce(0) { $0 + $1.micros } }
    var texts: Int { uses.filter(\.key.isText).values.reduce(0) { $0 + $1.count } }
    var textMicros: Int { uses.filter(\.key.isText).values.reduce(0) { $0 + $1.micros } }

    subscript(use: GeminiUse) -> GeminiUseTotal { uses[use] ?? GeminiUseTotal() }
}

struct GeminiCredit: Codable, Equatable, Sendable {
    let micros: Int
    let day: String
}

struct GeminiCreditBalance: Equatable, Sendable {
    let purchased: Int
    let remaining: Int
    let expires: String
    let isExpired: Bool
}
