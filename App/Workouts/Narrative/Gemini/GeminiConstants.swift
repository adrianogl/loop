import Foundation

enum GeminiConstants {
    static let keychainAccount = "gemini-api-key"
    static let interactionsURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!
    static let modelURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-helium")!
    static let studioURL = URL(string: "https://aistudio.google.com/apikey")!
    static let model = "gemini-helium"
    static let revision = "2026-05-20"
    static let keyHeader = "x-goog-api-key"
    static let revisionHeader = "api-revision"
    static let textTimeout: TimeInterval = 120
    static let conversationTimeout: TimeInterval = 60
    static let checkTimeout: TimeInterval = 20

    static let inputNanosPerToken = 1_500
    static let outputNanosPerToken = 7_500
    static let nanosPerMicro = 1_000
    static let microsPerDollar = 1_000_000.0

    static let maxTextOutput = 16_384
    static let maxConversationOutput = 4_096

    static let monthlyMicros = 3_200_000
    static let conversationMonthlyMicros = 1_000_000
    static let monthlyTexts = 40
    static let dailyTexts = 3
    static let typicalTextMicros = 60_000
    static let typicalTextBytes = 16_000
    static let generationsPerText = 2
    static let reservedRunsPerWeek = 6
    static let daysPerWeek = 7
    static let inProgressSeconds: TimeInterval = 600

    static let ledgerPrefix = "gemini.usage."
    static let creditKey = "gemini.credit"
    static let pauseKey = "gemini.pause"
    static let keptDays = 400
    static let keptTextDays = 60
    static let rowSeparator: Character = "|"

    static let shortPause: TimeInterval = 600
    static let longPause: TimeInterval = 3_600

    static let invalidKeyMarkers = ["API_KEY_INVALID", "API key not valid", "API key expired"]
    static let neverSent: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff, .callIsActive,
        .secureConnectionFailed,
    ]
}
