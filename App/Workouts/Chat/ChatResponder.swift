import Foundation
import LoopCore
import SwiftData

@MainActor struct ChatResponder {
    let context: WorkoutChatContext
    let activityId: Int64
    let gemini: GeminiModel?
    let container: ModelContainer?
    let watch: WatchKind?
    var apple: (@Sendable (_ question: String, _ history: [ChatMessage]) async -> ChatMessage)?
    var isAppleAvailable = WorkoutChatEngine.isAvailable

    private typealias C = ChatSharingConstants

    func sharedFacts() async -> [String]? {
        guard let container, gemini?.isOn == true else { return nil }
        let sharing = context.sharing
        let activityId = activityId
        let watch = watch
        return await Task.detached(priority: .userInitiated) { () -> [String]? in
            switch sharing {
            case .none: return nil
            case .planned(let input): return NarrativeSharing.history(container: container, watch: watch).map { ChatSharedFacts.planned(input, history: $0) }
            case .facts(let facts): return NarrativeSharing.history(container: container, watch: watch).flatMap { ChatSharedFacts.shared(facts, history: $0) }
            case .workout:
                guard DetailedNarrativePrivacy.canSend(activityId) else { return nil }
                return DetailedNarrativeSource.load(activityId: activityId, container: container, watch: watch).map {
                    let request = DetailedNarrativeFacts.request($0)
                    return request.facts + request.blocks.flatMap { block in block.facts.map { "\(block.title): \($0)" } }
                }
            }
        }.value
    }

    func source(facts: [String]?) -> ChatSource? {
        if facts != nil, let gemini, gemini.block(.conversation) == nil { return .gemini }
        return isAppleAvailable ? .apple : nil
    }

    func answer(_ question: String, facts: [String]?, history: [ChatMessage]) async -> ChatMessage {
        if let facts, let gemini, source(facts: facts) == .gemini {
            let prompt = GeminiChatPrompt.make(question: question, facts: facts, history: history)
            if case .text(let reply) = await gemini.write(prompt, use: .conversation), let text = GeminiChatPrompt.answer(reply) {
                let known = facts + [question] + GeminiChatPrompt.turns(history).flatMap { [$0.question, $0.answer] }
                return ChatMessage(
                    role: .assistant, text: text, unverified: !WorkoutChatEngine.numbersMatch(text, source: known.joined(separator: "\n")), source: .gemini
                )
            }
        }
        guard isAppleAvailable else {
            return ChatMessage(role: .assistant, text: gemini?.isOn == true && facts == nil ? C.localOnly : C.noAnswer)
        }
        if let apple { return await apple(question, history) }
        return await WorkoutChatEngine(context: context, history: history).answer(question)
    }
}
