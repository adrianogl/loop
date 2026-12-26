import Foundation

enum GeminiChatPrompt {
    private typealias C = ChatSharingConstants

    static func make(question: String, facts: [String], history: [ChatMessage]) -> GeminiPrompt {
        let input = Input(
            facts: Array(facts.prefix(C.maxFacts)), conversation: turns(history).map { Input.Turn(question: $0.question, answer: $0.answer) },
            question: String(question.prefix(C.maxQuestion))
        )
        return GeminiPrompt(
            instructions: ([C.role] + NarrativePromptConstants.shared + C.rules).joined(separator: "\n"),
            input: NarrativePromptConstants.json(input), schema: .object([GeminiField(name: "answer", schema: .text)]),
            thinking: .low, maxOutputTokens: GeminiConstants.maxConversationOutput, timeout: C.timeout
        )
    }

    static func answer(_ text: String) -> String? {
        guard let reply = try? JSONDecoder().decode(Reply.self, from: Data(text.utf8)) else { return nil }
        let answer = DetailedNarrativeCheck.clean(reply.answer)
        return answer.isEmpty ? nil : answer
    }

    static func turns(_ history: [ChatMessage]) -> [ChatTurn] {
        let pairs = zip(history, history.dropFirst()).compactMap { question, answer -> ChatTurn? in
            guard question.role == .user, answer.role == .assistant, answer.source == .gemini else { return nil }
            return ChatTurn(question: question.text, answer: answer.text)
        }
        return pairs.suffix(C.turns)
    }

    private struct Input: Encodable {
        struct Turn: Encodable {
            let question: String
            let answer: String
        }

        let facts: [String]
        let conversation: [Turn]
        let question: String
    }

    private struct Reply: Decodable {
        let answer: String
    }
}
