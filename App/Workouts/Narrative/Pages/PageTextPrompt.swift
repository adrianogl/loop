enum PageTextPrompt {
    private typealias C = PageTextConstants

    static func make(_ source: PageSource) -> GeminiPrompt {
        let forms = [source.topics.isEmpty ? nil : C.topicRule, source.asked.isEmpty ? nil : C.partRule].compactMap { $0 }
        let rules = [C.roles[source.kind] ?? ""] + NarrativePromptConstants.shared + (C.rules[source.kind] ?? []) + forms + [C.noDateRule]
        let input = Input(facts: source.facts, parts: source.asked.isEmpty ? nil : source.asked.map { Input.Part(part: $0.key, guide: $0.guide) })
        return GeminiPrompt(instructions: rules.joined(separator: "\n"), input: NarrativePromptConstants.json(input), schema: schema(source))
    }

    private static func schema(_ source: PageSource) -> GeminiSchema {
        var fields: [GeminiField] = []
        if !source.topics.isEmpty {
            fields.append(GeminiField(name: C.topicField, schema: .list(.topic, min: C.topicCount, max: C.topicCount)))
        }
        if !source.asked.isEmpty {
            let part = GeminiSchema.object([GeminiField(name: "part", schema: .choice(source.asked.map(\.key))), GeminiField(name: "text", schema: .text)])
            fields.append(GeminiField(name: C.partField, schema: .list(part, min: source.asked.count, max: source.asked.count)))
        }
        return .object(fields)
    }

    private struct Input: Encodable {
        struct Part: Encodable {
            let part: String
            let guide: String
        }

        let facts: [String]
        let parts: [Part]?
    }
}
