import Foundation
import HealthImport
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct DetailedNarrativeContextTests {
    private typealias F = DetailedNarrativeFixtures
    private static let approvedSummary = "Você terminou mais forte do que passou pelo meio. O ritmo caiu até o 7º tiro, a 3:55/km, e do 9º ao 12º voltou para a ponta rápida do alvo. No último, a FC média foi de 155 bpm, contra 163 no primeiro. Sobrou ritmo no fim."
    private static let approvedBlock = "Segurar o 1º dentro do alvo deve deixar a série mais regular."

    private func goal() -> GoalRecord { GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400) }
    private func current() -> ActivityRecord { F.record(F.twelve, name: "VO2 Fulano", id: F.garminId + 500) }

    private func request(_ others: [ActivityRecord] = [], goals: [GoalRecord] = [], watch: WatchKind? = .garmin) throws -> DetailedNarrativeRequest {
        DetailedNarrativeFacts.request(try #require(try F.source([current()] + others, watch: watch, goals: goals)))
    }

    private func thresholds(_ id: Int64, daysAgo: Int) -> ActivityRecord {
        F.record(F.thresholds(), name: "Tiros Fulano", id: id, daysAgo: daysAgo)
    }

    @Test func seriesFactsTellTheHalvesThePlacesAndTheRecovery() throws {
        let facts = try #require(request().blocks.first { $0.title == "12 × 400 m" }).facts

        #expect(facts.contains("Média do 1º ao 6º: 3:52/km; do 7º ao 12º: 3:52/km."))
        #expect(facts.contains("Um pouco acima do alvo, até 3% mais rápido: 1º"))
        #expect(facts.contains("Dentro do alvo: 2º, 3º, 4º, 5º, 6º, 7º, 8º, 9º, 10º, 11º, 12º"))
        #expect(facts.contains { $0.hasPrefix("Queda média da FC nas recuperações: ") })
        #expect(facts.count <= 20 && facts.allSatisfy { $0.count <= 240 })
    }

    @Test func otherFormatsAreSentWithoutHeartRate() throws {
        let sent = try request([5, 9, 14, 20].map { thresholds(F.garminId + 510 + Int64($0), daysAgo: $0) }).facts.filter { $0.hasPrefix("Treino do mesmo tipo") }

        #expect(sent == [5, 9, 14].map { "Treino do mesmo tipo \($0) dias antes, em formato diferente: 3 × 2 km, média de 4:00/km." })
    }

    @Test func runsWithoutBlocksListThePreviousOnes() throws {
        let runs = [(16, 0), (14, 7), (13, 14), (12, 21)].map { F.steady(kilometers: $0.0, id: F.garminId + 530 + Int64($0.1), daysAgo: $0.1, name: "Longão") }
        let facts = DetailedNarrativeFacts.request(try #require(try F.source(runs))).facts

        #expect(facts.contains("Treino parecido anterior, de 7 dias antes: pace de 5:00/km."))
        #expect(facts.filter { $0.hasPrefix("Outro treino") } == [
            "Outro treino parecido, 14 dias antes: 13,0 km, média de 5:00/km.", "Outro treino parecido, 21 dias antes: 12,0 km, média de 5:00/km.",
        ])
    }

    @Test func weekLoadUsesTheNumbersOfTheScreen() throws {
        let others = [(12, 2), (10, 4), (40, 12), (40, 20)].map { F.steady(kilometers: $0.0, id: F.garminId + 540 + Int64($0.1), daysAgo: $0.1) }
        let source = try #require(try F.source([current()] + others))
        let sent = DetailedNarrativeFacts.request(source).facts

        #expect(sent.contains("Carga: 22,0 km nos 7 dias antes deste treino; média de 20,0 km por semana nas 4 semanas anteriores a eles (10% acima da média)."))
        #expect(source.analysis.finding(.weekLoad)?.bars.map(\.value) == ["22,0 km", "20,0 km"])
        #expect(source.analysis.finding(.weekLoad)?.text == "10% acima da média.")
    }

    @Test func goalIsSentWithoutARaceName() throws {
        let work = try request(goals: [goal()]).facts
        let easy = DetailedNarrativeFacts.request(try #require(try F.source([F.record(F.easy, name: "Rodagem", id: F.garminId + 560)], goals: [goal()]))).facts

        #expect(work.suffix(2) == ["Meta de tempo: 10 km a 4:00/km.", "O ritmo nos tiros ficou 10 s/km mais rápido que o dessa meta."])
        #expect(easy.suffix(3) == ["Meta de tempo: 10 km a 4:00/km.", "O ritmo do treino ficou 60 s/km mais lento que o dessa meta.", "Rodagem e longão são mesmo mais lentos que o ritmo da meta."])
    }

    @Test func aRunThatCannotLeaveDropsTheWholeFact() throws {
        func allowed() -> [ActivityRecord] {
            [thresholds(F.garminId + 570, daysAgo: 9), F.steady(kilometers: 10, id: F.garminId + 571, daysAgo: 3), F.steady(kilometers: 40, id: F.garminId + 572, daysAgo: 12)]
        }
        func hasContext(_ facts: [String]) -> (earlier: Bool, load: Bool) {
            (facts.contains { $0.hasPrefix("Treino do mesmo tipo") }, facts.contains { $0.hasPrefix("Carga") })
        }

        #expect(try hasContext(request(allowed()).facts) == (true, true))
        #expect(try hasContext(request(allowed(), watch: .appleWatch).facts) == (false, false))
        for id in [HealthMapping.activityId(UUID()), StravaActivityId.make(2_000)] {
            #expect(try hasContext(request(allowed() + [thresholds(id, daysAgo: 5)]).facts) == (false, false))
            #expect(try hasContext(request(allowed() + [F.steady(kilometers: 8, id: id, daysAgo: 20)]).facts) == (true, false))
        }
    }

    @Test func contextKeepsNamesDatesAndIdsOut() throws {
        let other = thresholds(F.garminId + 580, daysAgo: 5)
        let day = try #require(other.localDay)
        let sent = try #require(String(data: JSONEncoder().encode(request([other], goals: [goal()])), encoding: .utf8))

        for secret in ["Fulano", "Praça", "Cidade", "\(F.garminId + 580)", day] { #expect(!sent.contains(secret)) }
    }

    @Test func approvedExampleIsAccepted() throws {
        let request = try request(goals: [goal()])
        let block = try #require(request.blocks.first { $0.title == "12 × 400 m" })
        let result = DetailedNarrativeCheck.accepted(DetailedNarrativeReply(summary: Self.approvedSummary, blocks: [.init(id: block.id, text: Self.approvedBlock)]), request: request)

        #expect(result == DetailedNarrative(summary: Self.approvedSummary, blocks: [block.id: Self.approvedBlock]))
    }

    @Test(arguments: [
        "O 8º tiro saiu a 3:55/km.", "O ritmo caiu até o 7º tiro, a 3:58/km.", "No último, a FC média foi de 151 bpm.", "Você rodou 57 km na semana.",
        "O 1º tiro saiu a 4:00/km.", "Você ficou 27 s/km mais rápido que a meta.",
    ])
    func inventedOrMisplacedNumbersAreRejected(text: String) throws {
        let request = try request([thresholds(F.garminId + 590, daysAgo: 9)], goals: [goal()])
        let block = try #require(request.blocks.first { $0.title == "12 × 400 m" })
        let result = DetailedNarrativeCheck.accepted(DetailedNarrativeReply(summary: text, blocks: [.init(id: block.id, text: text)]), request: request)

        #expect(result == .empty)
    }

    @Test func appTextPassesTheSameCheck() throws {
        let source = try #require(try F.source([current()]))
        let request = DetailedNarrativeFacts.request(source)
        let reply = DetailedNarrativeReply(
            summary: DetailedNarrativeFallback.summary(source.analysis, blocks: source.blocks), blocks: source.blocks.map { .init(id: $0.id, text: DetailedNarrativeFallback.text($0)) }
        )
        let result = DetailedNarrativeCheck.accepted(reply, request: request)

        #expect(result.summary == reply.summary)
        #expect(result.blocks.count == 3)
    }
}
