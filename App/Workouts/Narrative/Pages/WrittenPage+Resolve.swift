extension WrittenPage {
    static func resolve(gemini: PageText?, apple: [String: String], source: PageSource) -> WrittenPage {
        WrittenPage(
            topics: WrittenTopic.resolve(gemini: gemini?.topics, drafts: source.topics),
            parts: source.parts.reduce(into: [:]) { result, part in
                if let text = gemini?.parts?[part.key] {
                    result[part.key] = WrittenText(text: text, source: .gemini)
                } else if !part.draft.isEmpty {
                    result[part.key] = apple[part.draft].map { WrittenText(text: $0, source: .apple) } ?? WrittenText(text: part.draft, source: .app)
                }
            }
        )
    }
}

enum WrittenMark {
    static func text(_ sources: [SummaryTopicSource]) -> String? {
        if sources.contains(.gemini) {
            return sources.allSatisfy { $0 == .gemini } ? DetailedNarrativeConstants.geminiMark : WrittenMarkConstants.mixed
        }
        guard sources.contains(.apple) else { return nil }
        return sources.contains(.app) ? WrittenMarkConstants.mixedApple : DetailedNarrativeConstants.appleMark
    }
}

extension EvolutionWhyText {
    static func app(_ source: PageSource) -> EvolutionWhyText {
        EvolutionWhyText(week: nil, topics: source.topics.map { WrittenTopic(topic: $0, source: .app) })
    }
}
