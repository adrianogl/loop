import Foundation
import Testing
@testable import loop

@MainActor
@Suite struct DetailedMatrixTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias M = DetailedMatrixFixtures

    private func model(_ item: DetailedMatrixCase) throws -> DetailedAnalysisModel {
        let container = try F.container(item.records, readiness: item.readiness, goals: item.goals)
        let entries = item.records.first.map { WorkoutGoalCheck.entries(record: $0, runs: item.records, blocks: [], goals: item.goals) } ?? []
        return DetailedAnalysisModel(activityId: F.garminId, goalEntries: entries, plannedMeters: item.plannedMeters, context: container.mainContext)
    }

    private func texts(_ name: String) throws -> (section: (NarrativeSectionKind) -> String, all: String) {
        let model = try model(try #require(M.all.first { $0.name == name }))
        func section(_ kind: NarrativeSectionKind) -> String {
            model.drafts.sections.first { $0.kind == kind }.map { ([$0.text] + $0.steps.flatMap { [$0.title, $0.text] }).joined(separator: " ") } ?? ""
        }
        return (section, DetailedSectionsFixtures.plain(model))
    }

    @Test(arguments: ["VO2, todos fora e regulares", "VO2, todos mais rápidos que o alvo", "Limiar, todos fora e regulares", "Bloco único, fora e regular"])
    func steadyPaceOutOfTheTargetIsNotAGoodStart(name: String) throws {
        let texts = try texts(name)
        #expect(!texts.section(.workout).isEmpty && !texts.section(.workout).contains("na medida"))
        #expect(!texts.section(.next).contains("Repita essa saída"))
    }

    @Test func steadyPaceOnTheTargetIsAGoodStart() throws {
        for name in ["VO2, todos no alvo", "Limiar, todos no alvo", "VO2, sem alvo"] { #expect(try texts(name).section(.workout).contains("na medida"), "\(name)") }
    }

    @Test func highZoneTimeBelongsToTheWholeWorkout() throws {
        #expect(try texts("VO2, todos no alvo").section(.worked).contains("No treino inteiro, foram 14:00 em Z4–Z5."))
        #expect(try !texts("VO2, todos no alvo").section(.worked).contains("com 14:00"))
        let item = try #require(M.all.first { $0.name == "VO2, todos no alvo" })
        #expect(DetailedNarrativeFacts.request(try #require(try F.source(item.records))).facts.contains("Tempo em Z4–Z5 no treino inteiro: 14:00."))
    }

    @Test(arguments: ["Rodagem, interrompida e constante", "Longão, interrompido e constante"]) func interruptedRunIsNotPraised(name: String) throws {
        let texts = try texts(name)
        #expect(!texts.section(.workout).contains("na medida") && texts.section(.workout).contains("planejados"))
        #expect(!texts.section(.next).contains("Repita essa saída"))
    }

    @Test func singleBlockUsesTheSingular() throws {
        #expect(try texts("Bloco único, no alvo").section(.goal).contains("O ritmo no bloco foi"))
        for item in M.all { for wrong in ["nos bloco ", "nos tiro ", "os 1 ", "Os 1 ", "nos trecho "] { #expect(try !texts(item.name).all.contains(wrong), "\(item.name)") } }
    }

    @Test func heartRateDoesNotContradictThePace() throws {
        for item in M.all where item.name.contains("queda") || item.name.contains("caiu") || item.name.contains("recuperação") || item.name.contains("ganhou") {
            let text = try texts(item.name).section(.heartRate)
            #expect(!text.contains("sem ganho de ritmo") && !text.contains("sem perder ritmo"), "\(item.name)")
        }
        #expect(try texts("VO2, todos no alvo").section(.heartRate).contains("no mesmo ritmo"))
    }

    @Test(arguments: ["Bloco único, média no alvo com queda", "Bloco único, alvo de FC", "VO2, pirâmide", "VO2, alvo de FC", "Limiar, alvo de FC", "Limiar, escada 3 + 2 + 1 km"])
    func paceControlNeedsAPaceTargetAndAStablePace(name: String) throws {
        let text = try texts(name).section(.positive)
        #expect(!text.contains("segurou o ritmo") && !text.contains("controle de ritmo"))
    }

    @Test func steadySingleBlockOnTheTargetIsPositive() throws {
        #expect(try texts("Bloco único, no alvo").section(.positive).contains("segurou o ritmo pedido no bloco inteiro"))
    }

    @Test func volumeWithTheSamePaceIsNotTheSameLevel() throws {
        #expect(try texts("Histórico, o dobro de volume no mesmo ritmo").section(.compared).contains("Você fez mais com ritmo e FC parecidos."))
        #expect(try texts("Histórico, menos volume no mesmo ritmo").section(.compared).contains("Você fez menos com ritmo e FC parecidos."))
        #expect(try texts("Histórico, igual em tudo").section(.compared).contains("Os dois treinos saíram iguais em ritmo e FC."))
    }

    @Test func otherRunHeldThePaceWhenThisOneDidNot() throws {
        let text = try texts("Histórico, longão caiu aos poucos e o outro não").section(.compared)
        #expect(text.contains("No outro longão parecido, o ritmo não caiu antes do fim.") && !text.contains("também"))
    }

    @Test(arguments: ["Rodagem, descida na volta", "Longão, descida na volta"]) func downhillFinishIsNotReserve(name: String) throws {
        let text = try texts(name)
        #expect(!text.section(.workout).contains("guardou força"))
        #expect(text.section(.workout).contains("descida"))
        #expect(try texts("Longão, progressivo").section(.workout).contains("guardou força"))
    }

    @Test(arguments: ["Rodagem, descida forte na volta", "Longão, descida forte na volta"]) func fadeHiddenByTheDescentIsExplained(name: String) throws {
        let text = try texts(name)
        #expect(text.section(.workout).contains("com a ajuda da descida") && text.section(.workout).contains("Descontado o desnível"))
        #expect(!text.section(.summary).contains("O ritmo caiu"))
        #expect(!text.section(.next).contains("O pace caiu"))
    }

    @Test func workTimeWithoutPurposeStandsAlone() throws {
        var source = try #require(try F.source([M.record(M.block(Array(repeating: 248, count: 6)), "Tempo 6 km")]))
        source.purpose = nil
        #expect(DetailedWorkedText.paragraphs(source).first == "Foram 24:48 em ritmo forte. No treino inteiro, foram 14:00 em Z4–Z5.")
        for item in M.all { let text = try texts(item.name).section(.worked); if !text.contains("O objetivo") { #expect(!text.contains("Para isso"), "\(item.name)") } }
    }

    @Test func effectIsWrittenNaturally() throws {
        #expect(try texts("Rodagem curta, constante").section(.worked).contains("O relógio marcou 1,4 de efeito aeróbico: efeito pequeno."))
        #expect(try texts("Rodagem, 3 km").section(.worked).contains("O relógio marcou 0,8 de efeito aeróbico: sem efeito."))
        #expect(try texts("VO2, todos no alvo").section(.worked).contains("O relógio marcou 3,2 de efeito aeróbico, na faixa de melhora."))
        #expect(try texts("Prova, queda").section(.worked).contains("O relógio marcou 5,0 de efeito aeróbico, na faixa de esforço excessivo."))
    }

    @Test func singleBlockGoesFromStartToEnd() throws {
        let text = try texts("Bloco único, no alvo").section(.workout)
        #expect(text.contains("do começo ao fim") && !text.contains("do primeiro ao último"))
    }

    @Test func averageIsToldOnce() throws {
        let texts = try texts("Histórico, 14 e 8 km de rodagem parecidos")
        let changed = try self.texts("Histórico, 70 s/km mais lento")
        #expect(!texts.section(.compared).contains("Contra a média") && !changed.section(.compared).contains("Contra a média"))
        #expect(changed.section(.summary).contains("média"))
    }

    @Test func driftReferenceMentionsALongRunOnlyInOne() throws {
        #expect(try texts("Rodagem, constante e FC subindo").section(.heartRate).contains("num treino longo") == false)
    }

    @Test func groupsThatHeldThePaceAreToldOnce() throws {
        let text = try texts("Histórico, longões sem queda").section(.compared)
        #expect(text.components(separatedBy: "ritmo antes do").count + text.components(separatedBy: "não caiu").count + text.components(separatedBy: "não perdeu").count <= 4)
        #expect(!text.contains("começaram mais rápido"))
    }

    @Test func largeGapIsWrittenInMinutes() throws {
        let compared = try texts("Histórico, 70 s/km mais lento")
        #expect(compared.section(.compared).contains("1:10/km mais lento") && compared.section(.goal).contains("2:40/km mais lento"))
        #expect(try texts("Rodagem, 3 km").section(.goal).contains("1:30/km mais lento"))
        for item in M.all { #expect(try texts(item.name).all.contains(/(?:[6-9]\d|\d{3}) s\/km/) == false, "\(item.name)") }
    }

    @Test func writesEveryCase() throws {
        var texts: [String] = []
        for item in M.all {
            let model = try model(item)
            let headline = model.analysis?.comparison?.headline
            texts.append("# \(item.name)\n\(headline?.primary ?? "") \(headline?.secondary ?? "")\n\n" + DetailedSectionsFixtures.plain(model))
        }
        if let path = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] {
            try texts.joined(separator: "\n\n\n").write(to: URL(filePath: path).deletingLastPathComponent().appending(path: "matriz.txt"), atomically: true, encoding: .utf8)
        }
        #expect(texts.count == M.all.count)
    }
}
