import FITReader
import Insights
import LoopCore
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct WorkoutFeedbackRulesTests {
    private typealias F = WorkoutFeedbackFixtures

    @Test func fulfilledWorkoutWithTwoSeriesReadsAsApproved() {
        let previous = F.twoSeries.map { block in
            var block = block
            block.avgHeartRate = 165
            return block
        }

        let summary = F.summary(
            F.strideRecovery() + F.twoSeries, readiness: 40, previous: F.strideRecovery() + previous,
            context: F.context(next: F.planned(.easy, kilometers: 10), score: 92)
        )

        #expect(summary.headline == "Treino cumprido")
        #expect(summary.paragraph == "Os 12 tiros de 400 m saíram a 3:51/km de média, dentro do alvo, e os 3 de 200 m também foram bem. Sua FC ficou 5 bpm mais baixa que em 03/03, no mesmo pace.")
        #expect(summary.next == AnalysisNext(title: "Para amanhã", text: "Faça os 10 km de rodagem bem leves. Hoje foi forte e sua prontidão estava baixa."))
        #expect(summary.entries.map(\.title) == ["FC mais baixa no mesmo pace", "12 × 400 m no ritmo", "3 × 200 m no ritmo", "Prontidão baixa no dia"])
        #expect(summary.entries.map(\.tag) == [.good, .expected, .expected, .fix])
        #expect(summary.entries.map(\.evidence) == [
            "5 bpm a menos que em 03/03", "média 3:51/km · alvo 3:50–3:56", "3:37 · 3:44 · 3:43/km · alvo 3:40–3:46", "40 de 100",
        ])
        #expect(summary.entries.map(\.why) == [
            "Você fez o mesmo ritmo com menos esforço.",
            "O 1º, o 9º, o 11º e o 12º passaram do alvo por até 4 s/km. É pouco e não tira nota.",
            "Só o 1º passou, por 3 s/km.",
            "O treino saiu bem mesmo assim, mas o corpo vai pedir mais descanso.",
        ])
    }

    @Test func eachSeriesUsesItsOwnTarget() {
        let blocks = F.series([210, 232, 233], meters: 400, target: F.repTarget) + F.series([200, 223, 224], meters: 200, target: F.shortTarget, from: 4)

        let fixes = F.summary(blocks).entries.filter { $0.tag == .fix }

        #expect(fixes.map(\.title) == ["1º tiro de 400 m mais rápido que o alvo", "1º tiro de 200 m mais rápido que o alvo"])
        #expect(fixes[0].evidence?.contains("alvo 3:50–3:56") == true)
        #expect(fixes[1].evidence?.contains("alvo 3:40–3:46") == true)
    }

    @Test func fasterCountsAsErrorOnlyAboveTheScoreTolerance() {
        let target = F.pace(300, 310)
        let inside = F.summary(F.series([292, 305, 305], meters: 1_000, target: target))
        let outside = F.summary(F.series([290, 305, 305], meters: 1_000, target: target))

        #expect(inside.headline == "Treino cumprido")
        #expect(!inside.entries.contains { $0.tag == .fix })
        #expect(outside.headline != "Treino cumprido")
        #expect(outside.entries.first?.title == "1º tiro de 1 km mais rápido que o alvo")
    }

    @Test func moreThanFourRepeatsBecomeACount() {
        let passed = F.summary(F.series([227, 227, 227, 227, 227, 227, 233, 233, 233, 233, 233, 233], meters: 400, target: F.repTarget))
        let slow = F.summary(F.series([233, 240, 233, 240, 233, 240, 233, 240, 233, 240, 233, 233], meters: 400, target: F.repTarget))

        #expect(passed.entries.first?.why == "6 dos 12 tiros passaram do alvo por até 3 s/km. É pouco e não tira nota.")
        #expect(slow.headline == "Faltou ritmo em 5 dos 12 tiros")
        #expect(slow.entries.first?.title == "5 dos 12 tiros de 400 m mais lentos que o alvo")
        #expect(slow.entries.first?.evidence == "média 4:00/km · alvo 3:50–3:56")
    }

    @Test func fastStartSaysSoAndPointsToTheMiddleOfTheTarget() {
        let summary = F.summary(F.series([221, 221, 221, 221, 221, 233, 233, 233, 233, 240, 240, 240], meters: 400, target: F.repTarget))

        #expect(summary.headline == "Você começou forte demais")
        #expect(summary.paragraph == "Os 5 primeiros tiros saíram 9 s/km mais rápidos que o alvo e os últimos perderam ritmo.")
        #expect(summary.next == AnalysisNext(title: "Para o próximo", text: "Na próxima, faça o primeiro perto de 3:53."))
    }

    @Test func slowEndExplainsWithTheNightSleep() {
        let blocks = F.series([233, 233, 244, 244, 244], meters: 1_000, target: F.repTarget)

        let summary = F.summary(blocks, day: DayCondition(sleepSeconds: 18_600))

        #expect(summary.headline == "Faltou ritmo nos 3 últimos")
        #expect(summary.paragraph == "Você segurou o alvo até o 2º tiro de 1 km e depois ficou 8 s/km mais lento. A noite foi de 5h10 de sono, o que pode explicar.")
        #expect(summary.entries.map(\.title) == ["3º, 4º e 5º tiros de 1 km mais lentos que o alvo", "2 dos 5 tiros de 1 km no ritmo"])
    }

    @Test func headlineFollowsTheScore() {
        let blocks = F.series([233, 233, 233], meters: 1_000, target: F.repTarget)
        let oneMiss = F.series([233, 233, 233, 244, 233, 233], meters: 1_000, target: F.repTarget)

        #expect(F.summary(blocks, context: F.context(score: 95, reason: .lessEfficient)).headline == "Treino cumprido")
        #expect(F.summary(blocks, context: F.context(score: 70, reason: .lessEfficient)).headline == "Ritmo cumprido, com mais esforço")
        #expect(F.summary(oneMiss, context: F.context(score: 88)).headline == "Bom treino: 5 dos 6 tiros no alvo")
        #expect(F.summary(oneMiss, context: F.context(score: 60)).headline == "Faltou ritmo em 1 dos 6 tiros")
    }

    @Test func shortSeriesOutsideTheScoreDoesNotChangeTheHeadline() {
        let blocks = F.series([233, 233, 233], meters: 1_000, target: F.repTarget) + F.series([200, 200], meters: 200, target: F.shortTarget, from: 4)

        let summary = F.summary(blocks)

        #expect(summary.headline == "Treino cumprido")
        #expect(summary.paragraph == "Os 3 tiros de 1 km saíram a 3:53/km de média, dentro do alvo.")
        #expect(summary.entries.contains { $0.tag == .fix && $0.title == "1º e 2º tiros de 200 m mais rápidos que o alvo" })
    }

    @Test func strideRecoveryStaysOut() {
        let blocks = F.strideRecovery() + F.series([233, 233, 233], meters: 1_000, target: F.repTarget)

        #expect(assess(blocks, context: AssessmentContext()).positives.contains { $0.kind == .goodRecovery })
        #expect(F.summary(blocks).entries.map(\.title) == ["3 × 1 km no ritmo"])
    }

    @Test func paragraphNeverPassesThreeSentences() {
        let blocks = F.series([210, 244, 233, 210, 244, 233], meters: 1_000, target: F.repTarget)
            + [F.block("Tiro", ordinal: 7, meters: 1_000, done: 500, pace: 233, target: F.repTarget, status: .incomplete)]

        let summary = F.summary(blocks, day: DayCondition(sleepSeconds: 18_000))

        #expect(summary.sentences.count == 3)
        #expect(summary.headline == "1 dos 7 tiros de 1 km ficou incompleto")
    }

    @Test func easyRunOnTargetReadsShort() {
        let run = F.block("Bloco", ordinal: 1, meters: 10_000, pace: 300, target: F.pace(290, 310), heartRate: 140, zone: 2, status: .inTarget)
        let steady = Finding(group: .positive, kind: .steadyPace, blockOrdinal: 0, facts: [FindingFact.fastestPace: 298, FindingFact.slowestPace: 302])

        let summary = F.summary([run], extra: [steady], name: "Rodagem 10 km")

        #expect(summary.headline == "Rodagem no ponto")
        #expect(summary.paragraph == "10 km a 5:00/km, em ritmo parelho e com a FC em Z2.")
        #expect(summary.entries.first?.title == "Rodagem de 10 km no ritmo")
    }

    @Test func driftExplainsWithTheHeatOnlyWhenItWasHot() {
        let run = F.block("Bloco", ordinal: 1, meters: 10_000, pace: 300, target: F.pace(290, 310), heartRate: 148, zone: 3, status: .inTarget)
        let drift = Finding(group: .attention, kind: .cardiacDrift, blockOrdinal: 0, facts: [FindingFact.fromHR: 140, FindingFact.toHR: 154, FindingFact.rise: 0.1])

        let hot = F.summary([run], extra: [drift], name: "Rodagem 10 km", context: F.context(temperature: 30))
        let mild = F.summary([run], extra: [drift], name: "Rodagem 10 km", context: F.context(temperature: 18))

        #expect(hot.headline == "A FC subiu 10% com o ritmo igual")
        #expect(hot.paragraph == "10 km a 5:00/km, dentro do alvo. A FC foi de 140 para 154 bpm. Fazia 30 °C, e o calor costuma causar isso.")
        #expect(hot.next?.text == "Beba água durante o treino.")
        #expect(mild.paragraph == "10 km a 5:00/km, dentro do alvo. A FC foi de 140 para 154 bpm.")
    }

    @Test func highLoadReadsInPlainWords() {
        let summary = F.summary(F.series([233, 233, 233], meters: 1_000, target: F.repTarget), ratio: 1.6)

        #expect(summary.entries.last?.title == "Você correu bem mais nesta semana que nas últimas quatro")
        #expect(summary.next?.text == "Segure o volume nos próximos dias.")
    }

    @Test func nextUsesThePlanAndMovesTheTipToTheList() {
        let blocks = F.series([233, 233, 244, 244, 244], meters: 1_000, target: F.repTarget)

        let tomorrow = F.summary(blocks, context: F.context(next: F.planned(.optionalEasy, kilometers: 6)))
        let later = F.summary(blocks, context: F.context(next: F.planned(.long, kilometers: 20, daysAhead: 3)))
        let nextMorning = F.summary(blocks, context: F.context(next: F.planned(.easy, kilometers: 8), today: F.day.adding(days: 1)))

        #expect(tomorrow.next == AnalysisNext(title: "Para amanhã", text: "Se for correr os 6 km opcionais, vá bem leve. Hoje foi forte."))
        #expect(later.next == AnalysisNext(title: "Para o próximo", text: "Comece os 20 km do longão devagar e guarde força para o fim."))
        #expect(nextMorning.next == AnalysisNext(title: "Para hoje", text: "Faça os 8 km de rodagem bem leves. Este treino foi forte."))
        #expect(tomorrow.entries[0].why?.hasSuffix("Na próxima, mire 3:53/km desde o primeiro.") == true)
    }

    @Test func lowerHeartRateInFewBlocksStaysOnlyInTheList() {
        let blocks = F.series([233, 233, 233, 233], meters: 1_000, target: F.repTarget)
        var previous = blocks
        previous[0].avgHeartRate = 166

        let summary = F.summary(blocks, previous: previous)

        #expect(summary.entries.first?.title == "FC mais baixa no mesmo pace em 1 dos 4 tiros")
        #expect(summary.sentences.count == 1)
    }

    @Test func freeRunHasNoResultToJudge() {
        let blocks = (1 ... 5).map { ordinal in
            WorkoutBlock(kind: .active, ordinal: ordinal, label: "Km \(ordinal)", prescribed: nil, laps: [], seconds: 300, distance: 1_000, avgSpeed: 1_000.0 / 300, avgHeartRate: 145, maxHeartRate: 150, dominantZone: 2, status: .noTarget)
        }

        let summary = F.summary(blocks)

        #expect(summary.headline == "Corrida de 5,0 km a 5:00/km")
        #expect(summary.paragraph == nil)
        #expect(summary.next == nil)
    }

    @Test func singleBlockAFewSecondsFasterIsCloseToTheTarget() {
        let run = F.block("Bloco", ordinal: 1, meters: 10_000, pace: 285, target: F.pace(290, 310), heartRate: 140, zone: 2, status: .faster)
        let drift = Finding(group: .attention, kind: .cardiacDrift, blockOrdinal: 0, facts: [FindingFact.fromHR: 140, FindingFact.toHR: 154, FindingFact.rise: 0.1])
        let named = F.summary([run], extra: [drift], name: "Rodagem 10 km")
        let repeated = F.summary([F.block("Tiro", ordinal: 1, meters: 3_000, pace: 226, target: F.repTarget, status: .faster)])

        for paragraph in [named.paragraph ?? "", repeated.paragraph ?? ""] {
            #expect(paragraph.contains("bem perto do alvo"), "\(paragraph)")
            #expect(!paragraph.contains("dentro do alvo"), "\(paragraph)")
        }
    }

    @Test func progressiveRunOnTargetIsInsideTheTarget() {
        let blocks = [
            F.block("Bloco", ordinal: 1, meters: 3_000, pace: 300, target: F.pace(295, 305), status: .inTarget),
            F.block("Bloco", ordinal: 2, meters: 3_000, pace: 280, target: F.pace(275, 285), status: .inTarget),
            F.block("Bloco", ordinal: 3, meters: 3_000, pace: 260, target: F.pace(255, 265), status: .inTarget),
        ]

        let paragraph = F.summary(blocks).paragraph ?? ""

        #expect(paragraph.contains("dentro do alvo"), "\(paragraph)")
        #expect(!paragraph.contains("bem perto"), "\(paragraph)")
    }

    @Test(arguments: [(1.6, "1,6 vez"), (1.96, "2,0 vezes"), (4.0, "4,0 vezes")])
    func highLoadAgreesInNumber(ratio: Double, text: String) {
        let summary = F.summary(F.series([233, 233, 233], meters: 1_000, target: F.repTarget), ratio: ratio)

        #expect(summary.entries.contains { $0.evidence == "carga \(text) a média das 4 semanas" })
    }
}
