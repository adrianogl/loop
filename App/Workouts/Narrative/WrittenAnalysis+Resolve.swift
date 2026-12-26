extension WrittenAnalysis {
    static func resolve(gemini: DetailedNarrative?, apple: [String: String], drafts: NarrativeDrafts) -> WrittenAnalysis {
        let isOld = gemini.map { $0.topics == nil && $0.sections == nil && $0.parts == nil } ?? false
        var texts = gemini?.sections?.flatMap { [$0.text] + $0.steps.flatMap { [$0.title, $0.text] } }.flatMap(NarrativeNote.sentences) ?? []
        func completed(_ section: NarrativeSection) -> WrittenSection {
            let own = drafts.notes[section.kind] ?? []
            var written = WrittenSection(section: section, source: .gemini)
            if section.kind == .next {
                let steps = section.steps.map { $0.title + " " + $0.text }.joined(separator: " ")
                written.steps = own.compactMap { $0.missingStep(from: texts, steps: steps) }
            } else {
                written.notes = own.compactMap { $0.missing(from: texts, section: [.heartRate, .context].contains(section.kind) ? section.text : "") }
                texts += written.notes
            }
            return written
        }
        let sections = NarrativeSectionKind.allCases.compactMap { kind -> WrittenSection? in
            let own = drafts.sections.first { $0.kind == kind }
            let hasData = own != nil || !NarrativeDraftConstants.kindsThatNeedData.contains(kind)
            if hasData, let section = gemini?.sections?.first(where: { $0.kind == kind }) { return completed(section) }
            guard var draft = own else { return nil }
            let paragraphs = draft.paragraphs
            let rewritten = paragraphs.filter { apple[$0] != nil }.count
            guard rewritten > 0 else { return WrittenSection(section: draft, source: .app) }
            draft.text = paragraphs.map { apple[$0] ?? $0 }.joined(separator: "\n")
            return WrittenSection(section: draft, source: .apple, isPartial: rewritten < paragraphs.count)
        }
        let parts = drafts.parts.reduce(into: [String: [WrittenPart]]()) { result, item in
            let own = item.value.map { WrittenPart(part: $0, source: .app) }
            let texts = gemini?.parts?[item.key] ?? []
            let saved = texts.compactMap { $0.map { WrittenPart(part: $0, source: .gemini) } }
            guard texts.count == own.count else {
                result[item.key] = saved.isEmpty ? own : saved
                return
            }
            result[item.key] = zip(texts, own).map { text, draft in text.map { WrittenPart(part: $0, source: .gemini) } ?? draft }
        }
        return WrittenAnalysis(
            topics: WrittenTopic.resolve(gemini: gemini?.topics, drafts: drafts.topics),
            sections: isOld && gemini?.summary != nil ? sections.filter { !NarrativeDraftConstants.oldSummaryKinds.contains($0.section.kind) } : sections, parts: parts, oldSummary: isOld ? gemini?.summary : nil, oldBlocks: isOld ? gemini?.blocks ?? [:] : [:]
        )
    }
}

extension WrittenAnalysis {
    var sources: [SummaryTopicSource] {
        let old: [SummaryTopicSource] = oldSummary == nil && oldBlocks.isEmpty ? [] : [.gemini]
        return old + sections.flatMap(\.sources) + parts.filter { oldBlocks[$0.key] == nil }.flatMap { $0.value.map(\.source) }
    }

    func sections(_ kinds: [NarrativeSectionKind]) -> [WrittenSection] { sections.filter { kinds.contains($0.section.kind) } }
}

extension WrittenTopic {
    static func resolve(gemini: [SummaryTopic]?, drafts: [SummaryTopic]) -> [WrittenTopic] {
        let own = drafts.map { WrittenTopic(topic: $0, source: .app) }
        guard let gemini, !gemini.isEmpty else { return own }
        let missing = max(DetailedNarrativePromptConstants.minTopics - gemini.count, 0)
        let titles = Set(gemini.map(\.title))
        return gemini.map { WrittenTopic(topic: $0, source: .gemini) } + own.filter { !titles.contains($0.topic.title) }.prefix(missing)
    }
}

extension WrittenSummary {
    func topics(_ drafts: [SummaryTopic]) -> [WrittenTopic] {
        WrittenTopic.resolve(gemini: gemini, drafts: drafts)
    }
}
