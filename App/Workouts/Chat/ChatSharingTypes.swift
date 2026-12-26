import Foundation

enum ChatSharing: Sendable {
    case none
    case workout
    case planned(BriefingInput)
    case facts([SharedFact])
}

enum ChatSource: String, Codable, Equatable, Sendable {
    case gemini, apple
}

struct ChatTurn: Equatable, Sendable {
    let question: String
    let answer: String
}
