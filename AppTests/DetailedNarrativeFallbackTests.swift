import Foundation
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct DetailedNarrativeFallbackTests {
    private typealias F = DetailedNarrativeFixtures

    private func texts(_ run: SyntheticRun, id: Int64, name: String = "VO2") throws -> (summary: String, blocks: [String: String]) {
        let source = try #require(try F.source([F.record(run, name: name, id: F.garminId + id)]))
        let blocks = Dictionary(uniqueKeysWithValues: source.blocks.map { ($0.title, DetailedNarrativeFallback.text($0)) })
        return (DetailedNarrativeFallback.summary(source.analysis, blocks: source.blocks), blocks)
    }

    @Test func seriesTellsWhereThePaceFellAndCameBack() throws {
        let result = try texts(F.twelve, id: 400)

        #expect(result.summary == "Você terminou mais forte do que passou pelo meio dos tiros. Foram 9,0 km no total, com 5,4 km nos tiros a 3:50/km e FC média de 158 bpm. Todos os 15 tiros ficaram no alvo ou um pouco acima dele.")
        #expect(result.blocks["12 × 400 m"] == "Você abriu a 3:46/km, um pouco acima do alvo. O ritmo caiu até o 7º, a 3:55/km, e depois voltou: o último saiu a 3:50/km. Dos 12 tiros, 11 ficaram dentro do alvo e 1 saiu um pouco acima. No último, a FC média foi de 155 bpm, contra 163 no primeiro, em ritmo parecido. Sobrou ritmo no fim. Segurar o 1º dentro do alvo deve deixar a série mais regular na próxima vez que você fizer um treino assim.")
        #expect(result.blocks["3 × 200 m"] == "Os 3 tiros saíram quase iguais, entre 3:40 e 3:42/km, todos dentro do alvo.")
    }

    @Test func fallingSeriesAsksForAnEasierStartOnlyWhenTheFirstWasFast() throws {
        let fast = try texts(F.repeats([226, 230, 232, 234, 238, 241]), id: 401)
        let onTarget = try texts(F.repeats([231, 232, 234, 236, 238, 241]), id: 402)

        #expect(fast.summary.hasPrefix("O ritmo caiu ao longo dos tiros."))
        #expect(try #require(fast.blocks["6 × 400 m"]).hasSuffix("Segurar o 1º dentro do alvo deve deixar a série mais regular na próxima vez que você fizer um treino assim."))
        #expect(try #require(onTarget.blocks["6 × 400 m"]).hasPrefix("Você abriu a 3:51/km, dentro do alvo. O ritmo caiu, e o último saiu a 4:01/km, o mais lento."))
        #expect(try #require(onTarget.blocks["6 × 400 m"]).hasSuffix("começar um pouco mais contido deve ajudar a segurar o ritmo até o fim."))
    }

    @Test func regularSeriesIsWorthRepeating() throws {
        let text = try #require(try texts(F.repeats([232, 233, 234, 232, 233]), id: 403).blocks["5 × 400 m"])

        #expect(text == "Os 5 tiros saíram quase iguais, entre 3:52 e 3:54/km, todos dentro do alvo. Vale repetir essa distribuição de ritmo quando fizer um treino assim.")
    }

    @Test func fasterThanTheRangeIsNeverCalledInsideTheTarget() throws {
        let slightly = try #require(try texts(F.repeats([227, 228, 227, 228]), id: 404).blocks["4 × 400 m"])
        let far = try #require(try texts(F.repeats([215, 216, 215, 216]), id: 405).blocks["4 × 400 m"])

        #expect(slightly.contains("todos um pouco acima do alvo"))
        #expect(far.contains("todos mais rápidos que o alvo"))
        #expect(!slightly.contains("dentro do alvo") && !far.contains("dentro do alvo"))
        #expect(!far.contains("Vale repetir"))
    }

    @Test(arguments: [(0.0, false), (1.5, true), (-1.5, true)])
    func heartRateNeedsAClearDifference(step: Double, isTold: Bool) throws {
        let text = try #require(try texts(F.repeats([232, 233, 234, 232, 233], heartRateStep: step), id: 406 + Int64(step * 2)).blocks["5 × 400 m"])

        #expect(text.contains("FC média") == isTold)
    }

    @Test func paceShapesFollowTheLimits() {
        func shape(_ paces: [Double]) -> DetailedPaceShape? { DetailedPaceReading(paces)?.shape }

        #expect(shape([240]) == nil)
        #expect(shape([240, 244, 241]) == .steady)
        #expect(shape([240, 245, 240]) == .recovered)
        #expect(shape([240, 249, 244]) == .partlyRecovered)
        #expect(shape([240, 243, 245]) == .faded)
        #expect(shape([245, 243, 240]) == .built)
        #expect(shape([240, 235, 241]) == .uneven)
    }

    @Test func runningComparesTheHalves() throws {
        func summary(_ paces: [Double], id: Int64) throws -> String {
            try texts(F.continuous(paces, heartRates: Array(repeating: 140, count: paces.count)), id: id, name: "Longão").summary
        }

        #expect(try summary(Array(repeating: 300, count: 8), id: 420).hasPrefix("Você manteve o ritmo: 5:00/km na primeira metade e 5:00/km na segunda."))
        #expect(try summary(Array(repeating: 300, count: 8), id: 421).hasSuffix("Vale repetir essa distribuição de ritmo quando fizer um treino assim."))
        #expect(try summary([310, 310, 310, 310, 300, 300, 300, 300], id: 422).hasPrefix("Você terminou mais rápido do que começou: 5:10/km na primeira metade e 5:00/km na segunda."))
        let slower = try summary([300, 300, 300, 300, 310, 310, 310, 310], id: 423)
        #expect(slower.hasPrefix("O ritmo caiu na segunda metade: de 5:00/km para 5:10/km."))
        #expect(slower.hasSuffix("começar um pouco mais contido deve ajudar a segurar o ritmo até o fim."))
    }
}
