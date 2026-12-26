import Foundation
import Narrative

enum DetailedNarrativeCheck {
    private typealias C = DetailedNarrativeConstants

    static func accepted(_ reply: DetailedNarrativeReply, request: DetailedNarrativeRequest) -> DetailedNarrative {
        let all = request.facts + request.blocks.flatMap { [$0.title] + $0.facts }
        let topics = reply.topics.map(\.cleaned).filter { $0.isAccepted(facts: all) }
        let parts = request.blocks.enumerated().reduce(into: [String: [NarrativePart?]]()) { result, item in
            let (index, block) = item
            let texts = reply.blocks?.first { $0.number == index + 1 }?.texts ?? []
            guard texts.count == block.parts.count else { return }
            let facts = request.facts + [block.title] + block.facts + block.parts
            let checked = zip(block.parts, texts).map { title, text -> NarrativePart? in
                let text = clean(text)
                return accepts(text, facts: facts, maxCharacters: C.maxBlockLength) ? NarrativePart(title: title, text: text) : nil
            }
            if checked.contains(where: { $0 != nil }) { result[block.id] = checked }
        }
        return narrative(topics: topics, sections: sections(reply, facts: all), parts: parts)
    }

    static func accepts(_ text: String, facts: [String], maxCharacters: Int) -> Bool {
        CoachFeedback.accepts(text, facts: facts, maxCharacters: maxCharacters) && DetailedNarrativePairs.agree(text, facts: facts)
    }

    static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: C.paragraphSeparator)
    }

    private static func sections(_ reply: DetailedNarrativeReply, facts: [String]) -> [NarrativeSection] {
        NarrativeSectionKind.allCases.compactMap { kind in
            guard kind != .next else {
                let steps = reply.steps.map { NarrativePart(title: clean($0.title), text: clean($0.text)) }.filter {
                    accepts($0.title, facts: facts, maxCharacters: C.maxStepLength) && accepts($0.text, facts: facts, maxCharacters: C.maxStepLength)
                }
                return steps.isEmpty ? nil : NarrativeSection(kind: kind, steps: steps)
            }
            guard let text = reply.sections.first(where: { $0.part == kind.rawValue }).map({ clean($0.text) }),
                  accepts(text, facts: facts, maxCharacters: C.maxSectionLength) else { return nil }
            return NarrativeSection(kind: kind, text: text)
        }
    }

    private static func narrative(topics: [SummaryTopic], sections: [NarrativeSection], parts: [String: [NarrativePart?]]) -> DetailedNarrative {
        guard !topics.isEmpty || !sections.isEmpty || !parts.isEmpty else { return .empty }
        return DetailedNarrative(
            summary: sections.isEmpty ? nil : sections.map(plain).joined(separator: C.paragraphSeparator),
            blocks: parts.mapValues { $0.compactMap { $0 }.map(plain).joined(separator: C.paragraphSeparator) },
            topics: topics.isEmpty ? nil : topics, sections: sections.isEmpty ? nil : sections, parts: parts.isEmpty ? nil : parts
        )
    }

    private static func plain(_ section: NarrativeSection) -> String {
        section.steps.isEmpty ? section.text : section.steps.map { sentence($0.title) + " " + $0.text }.joined(separator: C.paragraphSeparator)
    }

    private static func plain(_ part: NarrativePart) -> String {
        part.title.isEmpty ? part.text : sentence(part.title) + " " + part.text
    }

    private static func sentence(_ text: String) -> String {
        text.last.map { ".!?".contains($0) } == true ? text : text + "."
    }
}
