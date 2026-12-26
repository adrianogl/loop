enum SummaryTopicMark: String, Codable, Sendable {
    case good, standout, attention
}

struct SummaryTopic: Codable, Equatable, Sendable {
    let mark: SummaryTopicMark
    let title: String
    let detail: String
}

enum SummaryTopicSource: Equatable, Sendable {
    case gemini, apple, app
}
