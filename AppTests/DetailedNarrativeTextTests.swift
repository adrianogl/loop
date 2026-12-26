import Foundation
import Testing
@testable import loop

@MainActor
@Suite struct DetailedNarrativeTextTests {
    private typealias F = DetailedNarrativeFixtures
    private let request = DetailedNarrativeRequest(
        facts: ["Distância total: 10,0 km."],
        blocks: [
            .init(id: "1", title: "8 × 400 m", facts: ["Média: 3:50/km."]),
            .init(id: "2", title: "3 × 200 m", facts: ["Média: 3:40/km."]),
        ]
    )

    private func reply(_ summary: String, _ first: String, _ second: String) -> DetailedNarrativeReply {
        DetailedNarrativeReply(summary: summary, blocks: [.init(id: "1", text: first), .init(id: "2", text: second)])
    }

    @Test func eachPartIsCheckedOnItsOwn() {
        let result = DetailedNarrativeCheck.accepted(reply("Foram 10,0 km, com tiros a 3:50/km.", "A média foi de 3:49/km.", "A média foi de 3:40/km."), request: request)

        #expect(result.summary == "Foram 10,0 km, com tiros a 3:50/km.")
        #expect(result.blocks == ["2": "A média foi de 3:40/km."])
    }

    @Test func aBlockCannotUseTheNumberOfAnotherBlock() {
        let result = DetailedNarrativeCheck.accepted(reply("Foram 11 km.", "A média foi de 3:40/km.", "Fechou os 10,0 km a 3:40/km."), request: request)

        #expect(result.summary == nil)
        #expect(result.blocks.keys.sorted() == ["2"])
    }

    @Test func paragraphsAreKept() {
        let result = DetailedNarrativeCheck.accepted(reply("Foram 10,0 km.\n\n  Ritmo   firme.\n", "", ""), request: request)

        #expect(result == DetailedNarrative(summary: "Foram 10,0 km.\n\nRitmo firme.", blocks: [:]))
    }

    @Test func appTextUsesOnlyTheNumbersOfTheWorkout() throws {
        let source = try #require(try F.source([F.record(F.long, name: "Longão 16 km", climbingKm: 15)]))

        #expect(DetailedNarrativeFallback.summary(source.analysis, blocks: []) == "Você manteve o ritmo: 4:53/km na primeira metade e 4:50/km na segunda. Foram 16,0 km a 4:52/km. O km 15, com 30 m de subida, foi o mais lento, a 5:10/km. A FC subiu 4% para o mesmo ritmo entre as duas metades, dentro do normal. Vale repetir essa distribuição de ritmo quando fizer um treino assim.")
    }

    @Test func appTextDescribesEachBlock() throws {
        let source = try #require(try F.source([F.record(F.repeats(), name: "VO2")]))
        let texts = source.blocks.map(DetailedNarrativeFallback.text)

        #expect(DetailedNarrativeFallback.summary(source.analysis, blocks: source.blocks).contains("com 3,8 km nos tiros a 3:51/km e FC média de 160 bpm. 10 dos 11 tiros ficaram no alvo ou um pouco acima dele."))
        #expect(texts[0] == "Você rodou 3 km a 5:00/km, com FC média de 140 bpm, e fez 4 × 100 m de strides.")
        #expect(texts[1] == "Você abriu a 3:46/km, um pouco acima do alvo. O ritmo caiu até o 4º, a 3:59/km, e depois voltou: o último saiu a 3:48/km. Dos 8 tiros, 5 ficaram dentro do alvo, 2 saíram um pouco acima e 1 saiu mais lento. A FC média subiu de 160 bpm no primeiro para 167 no último, em ritmo parecido: o fim custou mais. Segurar o 1º dentro do alvo deve deixar a série mais regular na próxima vez que você fizer um treino assim.")
        #expect(texts[2] == "Você abriu a 3:37/km, um pouco acima do alvo. Depois o ritmo entrou no alvo, e o último saiu a 3:42/km. Dos 3 tiros, 2 ficaram dentro do alvo e 1 saiu um pouco acima.")
    }

    @Test func barsShareTheScaleWithTheTargetBand() throws {
        let blocks = try #require(try F.source([F.record(F.repeats(), name: "VO2")])).blocks
        let chart = DetailedBlockBuilder.chart(blocks[1], metric: .pace)
        let band = try #require(chart.band)

        #expect(chart.shares.max() == chart.shares[0])
        #expect(chart.shares[0] > band.upperBound)
        #expect(chart.shares[3] < band.lowerBound)
        #expect(band.contains(chart.shares[2]))
        #expect(DetailedBlockBuilder.chart(blocks[1], metric: .heartRate).band == nil)
        #expect(DetailedBlockText.caption(blocks[1], metric: .pace, explains: true) == "alvo 3:50 a 3:56/km · barra mais alta é mais rápida")
        #expect(DetailedBlockText.caption(blocks[1], metric: .heartRate, explains: true) == "FC média de cada tiro")
        #expect(DetailedBlockText.caption(blocks[0], metric: .pace, explains: false) == "3 km e 4 × 100 m")
    }

    @Test func quotaTurnsAtMidnightInThePacific() throws {
        let format = Date.ISO8601FormatStyle()
        let now = try format.parse("2026-12-31T07:30:00Z")

        #expect(DetailedNarrativeQuota.nextDay(after: now) == (try format.parse("2026-12-31T08:00:00Z")))
        #expect(DetailedNarrativeQuota.nextMonth(after: now) == (try format.parse("2027-01-01T08:00:00Z")))
    }

    private static let repeatFacts = ["8 tiros de 400 m.", "No alvo, contando até 3% mais rápido: 7 de 8.", "Média: 3:52/km.", "Alvo: 3:50 a 3:56/km.", "Pace de cada um, em ordem: 1º 3:46, 2º 3:51, 3º 3:54, 4º 3:59, 5º 3:56, 6º 3:53, 7º 3:52, 8º 3:48"]
    private static let kilometerFacts = ["Pace de cada km: km 1 5:00, km 2 4:56, km 15 5:10, km 16 4:45", "Pace médio: 4:52/km.", "Subida dos km com desnível, em metros: km 15 30", "Os km 14 e 15 levaram o pace de 4:50/km para 5:10/km."]

    private func isAccepted(_ text: String) -> Bool {
        let facts = Self.repeatFacts + Self.kilometerFacts
        let request = DetailedNarrativeRequest(facts: facts, blocks: [.init(id: "1", title: "8 × 400 m", facts: Self.repeatFacts)])
        let result = DetailedNarrativeCheck.accepted(reply(text, text, ""), request: request)
        #expect((result.summary == nil) == (result.blocks["1"] == nil))
        return result.summary != nil
    }

    @Test(arguments: [
        "O segundo tiro saiu a 3:51/km.", "O segundo km saiu a 4:56/km.", "Cada um dos 8 tiros ficou no alvo.", "O 4º tiro caiu de 3:54/km para 3:59/km.",
        "O km 15 levou o ritmo de 4:50/km para 5:10/km.", "O km 15 subiu 30 m e, no km 16, você fechou a 4:45/km.",
        "O km 15 subiu 30 m e ficou mais lento que o pace médio de 4:52/km.", "O km 15 foi o mais lento, e o último saiu a 4:45/km.",
        "O 4º tiro foi o mais lento e, no fim, você acelerou para 3:48/km.", "O 4º tiro saiu a 3:59/km.", "O 4º tiro: 3:59/km.", "Você abriu a 3:46/km no 1º tiro.",
        "O primeiro tiro saiu a 3:46/km e o oitavo tiro a 3:48/km.", "Do km 1 ao km 16 a 4:52/km de média.", "Depois do 4º tiro, a 3:48/km no fim.",
        "Você fez 3:46/km no 1º tiro, a 3:48/km no 8º tiro.", "Do 5º ao 8º tiro a 3:52/km.", "O ritmo foi de 4:52/km do km 2 ao km 16.",
        "Você manteve 4:52/km no km 2 e no km 16.", "Você passou a 5:00/km no km 1 e 4:45/km no km 16.",
    ])
    func rightTextIsAccepted(text: String) {
        #expect(isAccepted(text))
    }

    @Test(arguments: [
        "O 8º tiro saiu a 3:46/km.", "O segundo tiro saiu a 3:46/km.", "Você passou o km 15 a 4:45/km.", "O km 15 saiu a 4:45/km.", "Cinco dos oito tiros ficaram no alvo.",
        "O 4º tiro saiu a 3:58/km.", "Foram 9 tiros.", "Você fez 3:46/km no 8º tiro.", "Você passou a 5:00/km no km 16.", "O 1º tiro saiu a 3:46/km e o 8º tiro a 3:46/km.",
        "O 8º tiro ficou em 3:46/km.", "O quarto tiro foi a 3:56/km.", "Um segundo separou os tiros.",
    ])
    func wrongTextIsRejected(text: String) {
        #expect(!isAccepted(text))
    }

    @Test func wrongPairDropsOnlyItsPart() {
        let request = DetailedNarrativeRequest(facts: ["Distância total: 10,0 km."], blocks: [.init(id: "1", title: "8 × 400 m", facts: Self.repeatFacts)])
        let result = DetailedNarrativeCheck.accepted(
            DetailedNarrativeReply(summary: "Foram 10,0 km.", blocks: [.init(id: "1", text: "O 4º tiro saiu a 3:48/km.")]), request: request
        )

        #expect(result == DetailedNarrative(summary: "Foram 10,0 km.", blocks: [:]))
    }
}
