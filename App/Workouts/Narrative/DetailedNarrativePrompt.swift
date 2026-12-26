import Foundation

enum DetailedNarrativePrompt {
    private typealias C = DetailedNarrativePromptConstants

    static func make(_ request: DetailedNarrativeRequest) -> GeminiPrompt {
        let hasBlocks = !request.blocks.isEmpty
        let rules = [C.role] + NarrativePromptConstants.shared + C.rules + (hasBlocks ? C.blockRules : C.kilometerRules) + C.tone
        return GeminiPrompt(instructions: rules.joined(separator: "\n"), input: input(request), schema: schema(request))
    }

    private static func input(_ request: DetailedNarrativeRequest) -> String {
        let blocks = request.blocks.enumerated().map { index, block in
            Input.Block(number: index + 1, title: block.title, facts: block.facts, parts: block.parts.map { $0.isEmpty ? block.title : $0 })
        }
        return NarrativePromptConstants.json(Input(facts: request.facts, blocks: blocks.isEmpty ? nil : blocks))
    }

    private static func schema(_ request: DetailedNarrativeRequest) -> GeminiSchema {
        let written = NarrativeSectionKind.allCases.filter { $0 != .next }.map(\.rawValue)
        let section = GeminiSchema.object([GeminiField(name: "part", schema: .choice(written)), GeminiField(name: "text", schema: .text)])
        let step = GeminiSchema.object([GeminiField(name: "title", schema: .text), GeminiField(name: "text", schema: .text)])
        var fields = [
            GeminiField(name: "topics", schema: .list(.topic, min: C.minTopics, max: C.maxTopics)),
            GeminiField(name: "sections", schema: .list(section, min: 1, max: written.count)),
            GeminiField(name: "steps", schema: .list(step, min: 0, max: C.maxSteps)),
        ]
        if !request.blocks.isEmpty {
            let most = request.blocks.map(\.parts.count).max() ?? 1
            let block = GeminiSchema.object([
                GeminiField(name: "number", schema: .integer), GeminiField(name: "texts", schema: .list(.text, min: 1, max: max(most, 1))),
            ])
            fields.append(GeminiField(name: "blocks", schema: .list(block, min: request.blocks.count, max: request.blocks.count)))
        }
        return .object(fields)
    }

    private struct Input: Encodable {
        struct Block: Encodable {
            let number: Int
            let title: String
            let facts: [String]
            let parts: [String]
        }

        let facts: [String]
        let blocks: [Block]?
    }
}

extension GeminiSchema {
    static let topic = GeminiSchema.object([
        GeminiField(name: "mark", schema: .choice([SummaryTopicMark.good, .standout, .attention].map(\.rawValue))),
        GeminiField(name: "title", schema: .text), GeminiField(name: "detail", schema: .text),
    ])
}
