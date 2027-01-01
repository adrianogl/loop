import FITReader
import SwiftUI
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct ScoreDetailTextTests {
    private typealias F = ScoreDetailFixtures

    @Test func usualEfficiencyIsExplainedAsHalf() {
        let card = F.card(F.usual)
        #expect(card.value == 87)
        #expect(card.lead == ScoreLead(title: "Você fez o treino como pedido.", text: "Os 13 pontos que faltam são de eficiência: ela ficou perto do seu normal, que vale metade."))
        #expect(card.sum == "50 + 25 + 12")
        #expect(card.details[.cost]?.sentence == "Neste ritmo, sua FC costuma ser 142. Neste treino, foi 142.")
        #expect(card.details[.cost]?.scale?.ends.map(\.value) == ["FC 149", "FC 142", "FC 135"])
        #expect(card.details[.cost]?.table?.rows.map { $0.values.last } == ["142", "143", "142", "141", "142"])
        #expect(card.details[.execution]?.table?.rows.first?.values == ["5:10–5:40", "5:20"])
        #expect(card.details[.intent]?.table?.rows.first?.values == ["mín. 130", "142"])
        #expect(card.details[.intent]?.table?.rows.first?.name == "Rodagem")
        #expect(card.rows.map(\.name) == ["Execução", "Intenção", "Eficiência"])
    }

    @Test func slowBlockIsNamedWithItsPoints() {
        let card = F.card(F.oneSlow)
        #expect(card.value == 80)
        #expect(card.lead == ScoreLead(title: "Um bloco fora do ritmo tirou 13 pontos.", text: "Na eficiência, você foi melhor que o seu normal."))
        #expect(card.sum == "37 + 25 + 18")
        #expect(card.details[.execution]?.sentence == "3 de 4 blocos como pedido. O último saiu mais lento.")
        #expect(card.details[.execution]?.table?.rows.last?.values == ["4:08–4:15", "4:20 lento"])
        #expect(card.details[.execution]?.table?.rows.map(\.isOnTarget) == [true, true, true, false])
        #expect(card.details[.intent]?.table?.rows.map(\.name) == ["Aquecimento", "4 blocos", "Desaquecimento"])
    }

    @Test func firstTimeExplainsTheLimit() {
        let card = F.card(F.firstTime)
        #expect(card.value == 95)
        #expect(card.lead.text == "Ainda não há outro treino igual para comparar, por isso a nota vai até 95.")
        #expect(card.sum == "50 + 25 de 75, com limite de 95")
        #expect(card.details[.cost]?.table == nil)
        #expect(card.details[.intent]?.table?.rows.map(\.name) == ["Bloco 1", "Bloco 2", "Bloco 3"])
    }

    @Test func manyRepeatsAreGroupedAndTheMissIsNumbered() {
        let card = F.card(F.repeats)
        #expect(card.details[.execution]?.table?.rows.map(\.name) == ["9 × 400 m", "7º · 400 m"])
        #expect(card.details[.execution]?.sentence == "9 de 10 blocos como pedido. O 7º saiu mais lento.")
        #expect(card.details[.intent]?.table?.rows.first?.values == ["máx. 148", "152 alta"])
        #expect(card.details[.intent]?.sentence == "A FC passou do máximo em parte do treino.")
    }

    @Test func shortRepeatsByEffortAreExplainedByWhatWasDone() {
        let climbs = (1 ... 8).map { _ in F.block(meters: 200, pace: 235, heartRate: 135) }
        let card = F.card(ScoreDetailCase(blocks: [F.block(.warmup, meters: 3_000, pace: 293, heartRate: 142, target: 290 ... 304)] + climbs, workoutName: "Subidas 6,2 km"))
        #expect(card.value == 95)
        #expect(card.details[.execution]?.sentence == "Você fez as 8 repetições inteiras.")
        #expect(card.details[.execution]?.table?.rows.map(\.name) == ["8 × 200 m"])
        #expect(card.details[.execution]?.table?.rows.first?.values == ["por esforço", "0:47"])
    }

    @Test func missTooSmallToCostAPointIsStillMentioned() {
        let blocks = [F.block(meters: 4_000, pace: 290, heartRate: 150, target: 285 ... 300), F.block(meters: 1_000, pace: 276, heartRate: 150, target: 285 ... 300, status: .faster)]
        let card = F.card(ScoreDetailCase(blocks: blocks))
        #expect(card.lead.title == "Você fez o treino quase todo como pedido.")
        #expect(card.details[.execution]?.table?.rows.last?.values == ["4:45–5:00", "4:36 rápido"])
    }

    @Test func raceUsesGoalAndStrategy() {
        let card = F.card(F.race)
        #expect(card.lead.title == "O ritmo mais lento que a meta tirou 8 pontos.")
        #expect(card.details[.execution]?.table?.rows.first?.values == ["4:00", "4:04 lento"])
        #expect(card.details[.intent]?.sentence == "8 de 10 km a até 5 s do ritmo da estratégia.")
        #expect(card.details[.cost]?.table?.note == "Seu normal é o meio das provas anteriores de distância parecida, até 4.")
    }

    @Test func raceWithoutGoalDoesNotClaimTheGoal() {
        var item = F.race
        item.race = RaceScoreInput(raceDistance: 10_000, targetSeconds: nil, distance: 10_000, seconds: 2_440)
        let card = F.card(item)
        #expect(card.lead == ScoreLead(title: "Só a eficiência entrou na nota.", text: "Na eficiência, você foi melhor que o seu normal."))
    }

    @Test func raceWithinRoundingOfTheGoalIsOnGoal() {
        var item = F.race
        item.race = RaceScoreInput(raceDistance: 10_000, targetSeconds: 2_400, distance: 10_000, seconds: 2_401)
        let card = F.card(item)
        #expect(card.details[.execution]?.sentence == "Você correu no ritmo da meta ou mais rápido.")
        #expect(card.details[.execution]?.table?.rows.first?.values == ["4:00", "4:00"])
    }

    @Test func workoutWithoutTargetsDoesNotClaimItWasAsPlanned() {
        let blocks = [F.block(meters: 10_000, pace: 320, heartRate: 142)]
        let score = WorkoutScore(value: 60, items: [
            ScoreItem(part: .execution, points: 0, maximum: 0, reason: .noPrescription), ScoreItem(part: .intent, points: 0, maximum: 0, reason: .noPrescription),
            ScoreItem(part: .cost, points: 15, maximum: 25, reason: .moreEfficient),
        ])
        #expect(ScoreDetailText.lead(score, detail: ScoreDetail(), blocks: blocks).title == "Só a eficiência entrou na nota.")
    }

    @Test func incompleteHeartRateBlockIsNotCalledLow() {
        let target = StepTarget.heartRateBpm(low: 150, high: 160)
        let blocks = [
            F.block(meters: 3_000, pace: 300, heartRate: 155, step: target),
            F.block(meters: 1_500, pace: 300, heartRate: 155, status: .incomplete, planned: 3_000, step: target),
        ]
        let part = F.card(ScoreDetailCase(blocks: blocks)).details[.intent]
        #expect(part?.table?.rows.map { $0.values.last } == ["155", "155 incompleto"])
        #expect(part?.sentence == "Bloco incompleto não conta como dentro da faixa.")
    }

    @Test func windAndDescentExplainAPaceOutsideTheRange() {
        let windy = F.card(ScoreDetailCase(blocks: [F.block(meters: 10_000, pace: 342, heartRate: 142, target: 325 ... 335, wind: 0.03)]))
        #expect(windy.details[.execution]?.table?.note?.hasSuffix("O vento contra foi descontado.") == true)
        let descent = F.block(meters: 2_000, pace: 275, heartRate: 142, target: 300 ... 310, status: .faster)
        let table = ScoreTableBuilder.execution([ScoreExecutionFact(block: 0, status: .inTarget, weight: 550, credit: 1)], blocks: [descent], zones: F.zones)
        #expect(table?.rows.first?.isOnTarget == true)
        #expect(table?.note?.hasSuffix("Na descida, mais rápido conta como no ritmo.") == true)
    }

    @Test func missingDetailStillExplainsTheScore() throws {
        let score = try #require(F.score(F.usual))
        let card = ScoreDetailText.card(score, detail: nil, blocks: F.usual.blocks, zones: nil, workoutName: nil)
        #expect(card.lead.title == "Você fez o treino como pedido.")
        #expect(card.details[.execution]?.table == nil)
        #expect(card.details[.cost]?.scale == nil)
    }

    @Test func sumShowsDecimalsWhenRoundingDoesNotClose() {
        let score = WorkoutScore(value: 75, items: [
            ScoreItem(part: .execution, points: 37.5, maximum: 50, reason: .blocksOffTarget), ScoreItem(part: .intent, points: 25, maximum: 25, reason: nil),
            ScoreItem(part: .cost, points: 12.5, maximum: 25, reason: nil),
        ])
        #expect(ScoreDetailText.sum(score) == "37,5 + 25 + 12,5")
    }

    @Test func cardsRender() throws {
        let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
        let cases = [("igual", F.usual), ("lento", F.oneSlow), ("primeira", F.firstTime), ("tiros", F.repeats), ("prova", F.race)]
        for (name, item) in cases {
            for (device, width) in [("iphone", 440.0), ("ipad-vertical", 856), ("ipad-horizontal", 1_254)] {
                for scheme in [ColorScheme.light, .dark] {
                    let view = ScoreSummaryCard(card: F.card(item), isWide: width > 680).padding(BrandConstants.screenPadding).frame(width: width)
                        .background(BrandColors.background).environment(\.colorScheme, scheme)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    let image = try #require(renderer.uiImage)
                    #expect(abs(image.size.width - width) < 1)
                    if let output { try image.pngData()?.write(to: output.appending(path: "nota-\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro").png")) }
                }
            }
        }
        let large = ImageRenderer(content: ScoreSummaryCard(card: F.card(F.oneSlow)).frame(width: 375).dynamicTypeSize(.accessibility2).background(BrandColors.background))
        let image = try #require(large.uiImage)
        if let output { try image.pngData()?.write(to: output.appending(path: "nota-letra-grande.png")) }
    }
}
