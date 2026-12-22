import Foundation
import Testing
@testable import Insights

@Suite struct DetailedCoachTests {
    private func facts() throws -> [String] {
        try DetailedCoach.facts(for: #require(detailedScenario().analysis()))
    }

    @Test func factsOnlyDescribeTheWorkout() throws {
        let facts = try facts()

        #expect(facts.first == "Foram 12,7 de 20,0 km planejados.")
        #expect(facts.contains("A FC foi de 159 para 170 bpm do primeiro ao último km."))
        #expect(facts.contains("Do km 1 ao km 9 o pace ficou em 4:31/km."))
        #expect(!facts.contains { $0.contains("parecidos") || $0.contains("prontidão") || $0.contains("média semanal") || $0.contains("Gel") })
    }

    @Test func instructionsForbidInventingACause() {
        #expect(DetailedCoach.instructions.contains("você não pode inventar uma"))
        #expect(DetailedCoach.instructions.contains("Não compare com outros treinos"))
    }

    @Test func generatedTextIsAcceptedWhenItOnlyCitesNumbersFromTheFacts() async throws {
        let reply = "Você fez 12,7 de 20,0 km planejados. A FC foi de 159 para 170 bpm."

        #expect(await DetailedCoach.generate(try facts(), generator: FakeGenerator(reply: reply)) == reply)
    }

    @Test func generatedTextWithAnInventedNumberIsRejected() async throws {
        let facts = try facts()

        #expect(await DetailedCoach.generate(facts, generator: FakeGenerator(reply: "Foram 14 km.")) == nil)
        #expect(await DetailedCoach.generate(facts, generator: FakeGenerator(reply: "Foram 12,7 km!")) == nil)
    }
}
