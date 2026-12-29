import Insights
import Storage
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct DetailedStridesNarrativeTests {
    private typealias F = DetailedNarrativeFixtures

    private func records(previous: SyntheticRun = .easyWithStrides) -> [ActivityRecord] {
        [
            F.record(.easyWithStrides, name: "Rodagem 11 km"), F.record(previous, name: "Rodagem 11 km", id: F.garminId + 1, daysAgo: 7),
            F.steady(kilometers: 10, id: F.garminId + 2, daysAgo: 2),
        ]
    }

    @Test func tableTextAndFactsUseTheRunBeforeTheStrides() throws {
        let source = try #require(try F.source(records(), plannedMeters: 11_000))
        let pace = source.analysis.current.pace.map(WorkoutFormat.clock)
        let rows = DetailedScreenText.rows(source)
        let facts = DetailedNarrativeFacts.request(source).facts

        #expect(pace == "4:54")
        #expect(rows.map(\.title).first == "Este, 10,4 km + strides")
        #expect(rows.map(\.pace) == ["4:54", "5:00", "4:54"])
        #expect(rows.last?.title.hasSuffix("10,4 km + strides") == true)
        #expect(rows[1].title.hasSuffix("10,0 km"))
        #expect(facts.contains("Distância total: 11,1 km."))
        #expect(facts.contains("Distância antes dos strides do fim: 10,4 km."))
        #expect(facts.contains("Pace médio antes dos strides: 4:54/km."))
        #expect(facts.contains("Strides no fim, fora do pace, da FC média e da comparação: 6 strides de 100 m."))
        #expect(facts.contains("Sem paradas."))
        #expect(facts.contains { $0.hasPrefix("Outro treino parecido, 7 dias antes: 10,4 km + strides, média de 4:54/km") })
        #expect(DetailedComparedText.paragraphs(source).first?.contains("a rodagem teve 400 m a mais, o ritmo foi 6 s/km mais rápido") == true)
        #expect(DetailedNarrativeFallback.summary(source).contains("Você correu 10,4 km a 4:54/km antes dos strides"))
        #expect(DetailedPositiveText.paragraphs(source).joined().contains("11,1 km"))
    }

    @Test func appTextPassesTheNumberCheck() throws {
        let source = try #require(try F.source(records(), plannedMeters: 11_000))
        let facts = DetailedNarrativeFacts.request(source).facts

        for section in NarrativeDrafts.make(source).sections where [.summary, .workout, .worked, .context, .goal].contains(section.kind) {
            #expect(DetailedNarrativeCheck.accepts(section.text, facts: facts, maxCharacters: DetailedNarrativeConstants.maxSectionLength), "\(section.text)")
        }
    }
}
