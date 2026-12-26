import Foundation
import LoopCore

enum PageKind: String, Codable, Sendable {
    case week, evolution, race, eve, cycle

    var use: GeminiUse {
        switch self {
        case .week, .evolution: .plan
        case .race, .eve, .cycle: .closing
        }
    }
}

struct PagePart: Equatable, Sendable {
    let key: String
    let guide: String
    let draft: String
}

struct PageSource: Equatable, Sendable {
    let kind: PageKind
    let key: String
    var version = ""
    var facts: [String] = []
    var topics: [SummaryTopic] = []
    var parts: [PagePart] = []
    var canSend = false
    var isBackfill = false

    var id: String { [PageTextConstants.storeKey, kind.rawValue, key].joined(separator: ".") }
    var asked: [PagePart] { parts.filter { !$0.guide.isEmpty } }
    var attempt: String { id + "." + version }
}

struct PageText: Codable, Equatable, Sendable {
    var version = ""
    var topics: [SummaryTopic]?
    var parts: [String: String]?

    var isEmpty: Bool { topics == nil && parts == nil }
}

struct PageReply: Decodable, Equatable, Sendable {
    struct Part: Decodable, Equatable, Sendable {
        let part: String
        let text: String
    }

    var topics: [SummaryTopic]?
    var parts: [Part]?
}

struct WrittenText: Equatable, Sendable {
    let text: String
    let source: SummaryTopicSource
}

struct WrittenPage: Equatable, Sendable {
    var topics: [WrittenTopic] = []
    var parts: [String: WrittenText] = [:]

    var sources: [SummaryTopicSource] { topics.map(\.source) + parts.values.map(\.source) }
}

struct EvolutionWhyText: Equatable {
    var week: Day?
    let topics: [WrittenTopic]
}

struct PreviousEvolution: Equatable {
    let week: Day
    let topics: [WrittenTopic]
}
