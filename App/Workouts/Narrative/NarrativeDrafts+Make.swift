extension NarrativeDrafts {
    static func make(_ source: DetailedNarrativeSource, topics: [SummaryTopic] = []) -> NarrativeDrafts {
        let analysis = source.analysis
        func section(_ kind: NarrativeSectionKind, _ paragraphs: [String]) -> NarrativeSection { NarrativeSection(kind: kind, text: paragraphs.joined(separator: "\n")) }
        let sections = [
            section(.summary, [DetailedNarrativeFallback.summary(source)]), section(.workout, DetailedEvolutionText.paragraphs(source)),
            section(.heartRate, DetailedHeartRateText.paragraphs(source)), section(.worked, DetailedWorkedText.paragraphs(source)),
            section(.compared, DetailedComparedText.paragraphs(source)), section(.context, DetailedContextText.paragraphs(source)),
            section(.goal, DetailedGoalText.paragraphs(source)), section(.positive, DetailedPositiveText.paragraphs(source)),
            NarrativeSection(kind: .next, steps: DetailedStepsText.steps(source)),
        ].filter { !$0.text.isEmpty || !$0.steps.isEmpty }
        let notes: [NarrativeSectionKind: [NarrativeNote?]] = [
            .workout: [.completion(analysis), .fade(analysis), .pauses(analysis), .repeats(analysis)],
            .heartRate: [.drift(analysis), .heartRateAtPace(analysis)],
            .compared: NarrativeNote.paceHistory(analysis),
            .context: [.week(source), .readiness(source), .goal(source)],
            .positive: [.continuous(analysis)],
            .next: analysis.recommendations.map(NarrativeNote.init),
        ]
        let parts = Dictionary(uniqueKeysWithValues: source.blocks.map { ($0.id, DetailedBlockParts.parts($0, blocks: source.workoutBlocks)) }).filter { !$0.value.isEmpty }
        return NarrativeDrafts(topics: topics, sections: sections, notes: notes.mapValues { $0.compactMap { $0 } }.filter { !$0.value.isEmpty }, parts: parts)
    }
}

extension NarrativeSection {
    var paragraphs: [String] { text.split(whereSeparator: \.isNewline).map(String.init) }
}
