import Foundation
import Narrative

enum DetailedNarrativeCheck {
    private typealias C = DetailedNarrativeConstants

    static func accepted(_ reply: DetailedNarrativeReply, request: DetailedNarrativeRequest) -> DetailedNarrative {
        let summary = clean(reply.summary)
        let all = request.facts + request.blocks.flatMap { [$0.title] + $0.facts }
        let blocks = request.blocks.reduce(into: [String: String]()) { result, block in
            guard let text = reply.blocks.first(where: { $0.id == block.id }).map({ clean($0.text) }),
                  accepts(text, facts: request.facts + [block.title] + block.facts, maxCharacters: C.maxBlockLength) else { return }
            result[block.id] = text
        }
        return DetailedNarrative(summary: accepts(summary, facts: all, maxCharacters: C.maxSummaryLength) ? summary : nil, blocks: blocks)
    }

    private static func accepts(_ text: String, facts: [String], maxCharacters: Int) -> Bool {
        CoachFeedback.accepts(text, facts: facts, maxCharacters: maxCharacters) && DetailedNarrativePairs.agree(text, facts: facts)
    }

    private static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: C.paragraphSeparator)
    }
}
