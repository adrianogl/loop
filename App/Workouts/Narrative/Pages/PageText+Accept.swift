extension PageText {
    private typealias C = PageTextConstants

    static func accepted(_ reply: PageReply, source: PageSource) -> PageText {
        let topics = source.topics.isEmpty ? [] : (reply.topics ?? []).map(\.cleaned).filter { $0.isAccepted(facts: source.facts) && fits($0.title + " " + $0.detail, source) }
        let parts = source.asked.reduce(into: [String: String]()) { result, part in
            guard let text = reply.parts?.first(where: { $0.part == part.key }).map({ DetailedNarrativeCheck.clean($0.text) }),
                  DetailedNarrativeCheck.accepts(text, facts: source.facts, maxCharacters: C.maxPartLength), fits(text, source) else { return }
            result[part.key] = text
        }
        return PageText(version: source.version, topics: topics.isEmpty ? nil : topics, parts: parts.isEmpty ? nil : parts)
    }

    private static func fits(_ text: String, _ source: PageSource) -> Bool {
        func has(_ pattern: String, _ text: String) -> Bool { text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
        guard !has(C.relativeDayPattern, text) else { return false }
        return !has(C.climbPattern, text) || source.facts.contains { has(C.climbPattern, $0) }
    }
}

extension SummaryTopic {
    private typealias C = DetailedNarrativeConstants

    var cleaned: SummaryTopic {
        SummaryTopic(mark: mark, title: DetailedNarrativeCheck.clean(title), detail: DetailedNarrativeCheck.clean(detail))
    }

    func isAccepted(facts: [String]) -> Bool {
        DetailedNarrativeCheck.accepts(title, facts: facts, maxCharacters: C.maxTitleLength) && DetailedNarrativeCheck.accepts(detail, facts: facts, maxCharacters: C.maxDetailLength)
    }
}
