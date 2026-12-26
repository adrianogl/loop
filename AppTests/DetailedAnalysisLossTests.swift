import Insights
import Testing
@testable import loop

@MainActor
@Suite struct DetailedAnalysisLossTests {
    private typealias F = DetailedNarrativeFixtures

    static let narrative = DetailedNarrative(
        summary: nil, blocks: [:], topics: nil,
        sections: [
            NarrativeSection(kind: .workout, text: "Você rodou 12,0 km a 4:37/km e perdeu ritmo no fim."),
            NarrativeSection(kind: .heartRate, text: "A FC foi subindo aos poucos, sem salto em nenhum km."),
            NarrativeSection(kind: .context, text: "Sua prontidão era 58 no dia do treino."),
            NarrativeSection(kind: .next, steps: [NarrativePart(title: "Saia mais solto", text: "Segure o ritmo na primeira metade.")]),
        ]
    )

    private func model(planned: Double?) throws -> DetailedAnalysisModel {
        let container = try F.fadingLong()
        return DetailedAnalysisModel(activityId: F.garminId, goalEntries: [], plannedMeters: planned, context: container.mainContext)
    }

    private func screen(_ written: WrittenAnalysis) -> String {
        written.sections.flatMap { item in
            [item.section.text] + item.notes + (item.section.steps + item.steps).flatMap { [$0.title, $0.text] }
        }.joined(separator: "\n")
    }

    private func missing(_ analysis: DetailedAnalysis, from screen: String) -> [String] {
        let findings = analysis.findings.flatMap { finding in [finding.title, finding.text] + finding.bars.map(\.value) }
        let steps = analysis.recommendations.flatMap { [$0.title, $0.reason] }
        let numbers = (findings + steps).flatMap { $0.matches(of: /\d+(?:[:,]\d+)?/).map { String($0.output) } }
        return Set(numbers).filter { !screen.contains($0) }.sorted()
    }

    @Test func fixturesHaveEveryKindThatHadBars() throws {
        let analyses = try [nil, 20_000].compactMap { try model(planned: $0).analysis }

        #expect(Set(analyses.flatMap(\.findings).filter { !$0.bars.isEmpty }.map(\.kind)) == [.completion, .fadeKm, .hrDrift, .readiness, .weekLoad, .hrAtPace])
        #expect(Set(analyses.flatMap(\.recommendations).map(\.kind)).isSuperset(of: [.fuel, .swapDay]))
    }

    @Test(arguments: [nil, 20_000]) func appTextKeepsEveryItemOfTheOldLists(planned: Double?) throws {
        let model = try model(planned: planned)
        let written = WrittenAnalysis.resolve(gemini: nil, apple: [:], drafts: model.drafts)

        #expect(missing(try #require(model.analysis), from: screen(written)) == [])
        for title in try #require(model.analysis).recommendations.map(\.title) { #expect(screen(written).contains(title)) }
        #expect(written.sections.allSatisfy { $0.source == .app })
    }

    @Test(arguments: [nil, 20_000]) func geminiTextKeepsEveryItemOfTheOldLists(planned: Double?) throws {
        let model = try model(planned: planned)
        let text = screen(WrittenAnalysis.resolve(gemini: Self.narrative, apple: [:], drafts: model.drafts))

        #expect(missing(try #require(model.analysis), from: text) == [])
        #expect(text.components(separatedBy: "rontidão era 58").count == 2)
    }
}
