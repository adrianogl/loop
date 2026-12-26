import Foundation
import FoundationModels

struct AppleTextWriter: Sendable {
    var isAvailable: @Sendable () -> Bool
    var respond: @Sendable (_ instructions: String, _ prompt: String) async -> String?

    private typealias C = AppleTextConstants

    static let live = AppleTextWriter(
        isAvailable: { SystemLanguageModel.default.availability == .available },
        respond: { instructions, prompt in
            let session = LanguageModelSession(instructions: instructions)
            return try? await session.respond(to: prompt, options: GenerationOptions(temperature: AppleTextConstants.temperature)).content
        }
    )

    func rewrite(_ draft: String) async -> String? {
        guard sentences(draft).count > 1, isAvailable(), let reply = await respond(C.instructions, draft) else { return nil }
        let text = DetailedNarrativeCheck.clean(reply)
        let limit = max(draft.count * C.growth, C.minimumLimit)
        return keepsWords(text, of: draft) && DetailedNarrativeCheck.accepts(text, facts: [draft], maxCharacters: limit) ? text : nil
    }

    private func keepsWords(_ text: String, of draft: String) -> Bool {
        guard text != draft else { return false }
        var pending = sentences(draft)
        for sentence in sentences(text) {
            guard let used = pieces(sentence, from: pending) else { return false }
            for piece in used { pending.firstIndex(of: piece).map { _ = pending.remove(at: $0) } }
        }
        return pending.isEmpty
    }

    private func pieces(_ sentence: [String], from pending: [[String]]) -> [[String]]? {
        if pending.contains(sentence) { return [sentence] }
        for index in sentence.indices.dropLast() where C.joiningWords.contains(sentence[index]) {
            let first = Array(sentence[..<index])
            let second = Array(sentence[(index + 1)...])
            var rest = pending
            guard let position = rest.firstIndex(of: first) else { continue }
            rest.remove(at: position)
            if let match = rest.first(where: { lowercasedStart($0) == second }) { return [first, match] }
        }
        return nil
    }

    private func lowercasedStart(_ words: [String]) -> [String] {
        guard let first = words.first, first.dropFirst().allSatisfy(\.isLowercase) else { return words }
        return [first.lowercased()] + words.dropFirst()
    }

    private func sentences(_ text: String) -> [[String]] {
        text.replacing(C.sentenceEnd, with: "\n").split(whereSeparator: \.isNewline).map { words(String($0)) }.filter { !$0.isEmpty }
    }

    private func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map { $0.trimmingCharacters(in: C.wordEdges) }.filter { !$0.isEmpty }
    }
}
