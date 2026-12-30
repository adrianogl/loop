import Foundation
import Insights
import LoopCore
import SwiftData
import Testing
@testable import loop

@MainActor
@Suite struct SameEffortTextTests {
    private static let today = Day(iso: "2026-12-29")!

    private static func progress(
        _ kind: SameEffortKind, _ verdict: SameEffortVerdict, before: Double? = 304, now: Double? = 296
    ) throws -> SameEffortProgress {
        var value = try #require(SameEffortFixtures.report(today: today)[kind])
        value.verdict = verdict
        value.before = before
        value.now = now
        value.chance = 0.97
        return value
    }

    private static func headline(_ items: [SameEffortProgress], period: MetricPeriod = .sixMonths) -> String? {
        SameEffortText.headline(SameEffortReport(progress: items, endurance: nil), period: period).map { "\($0.primary) \($0.secondary)" }
    }

    @Test func headlineSaysWhereTheRunnerGotFaster() throws {
        let faster = try Self.progress(.easy, .faster)
        #expect(Self.headline([faster, try Self.progress(.threshold, .unclear)]) == "Mais rápido na rodagem que há 6 meses. No limiar, ainda sem mudança clara.")
        #expect(Self.headline([faster, try Self.progress(.threshold, .faster)], period: .oneYear) == "Mais rápido na rodagem e no limiar que há 1 ano. Com a mesma FC.")
        #expect(Self.headline([faster, try Self.progress(.threshold, .slower)]) == "Mais rápido na rodagem que há 6 meses. No limiar, mais lento.")
        #expect(Self.headline([faster]) == "Mais rápido na rodagem que há 6 meses. Com a mesma FC.")
    }

    @Test func headlineWithoutAGainIsHonest() throws {
        let unclear = try Self.progress(.easy, .unclear)
        #expect(Self.headline([unclear, try Self.progress(.threshold, .unclear)])
            == "Sem mudança clara em 6 meses. Na rodagem e no limiar, a diferença na mesma FC cabe na variação de um treino para outro.")
        #expect(Self.headline([try Self.progress(.easy, .slower), try Self.progress(.threshold, .insufficient)])
            == "Mais lento na rodagem que há 6 meses. No limiar, ainda faltam treinos para comparar.")
        #expect(Self.headline([try Self.progress(.easy, .insufficient)]) == nil)
        #expect(Self.headline([]) == nil)
    }

    @Test func blockNeverCallsAnUnclearChangeAGain() throws {
        let unclear = try Self.progress(.threshold, .unclear, before: 252, now: 250)
        #expect(SameEffortText.change(unclear) == SameEffortLine(text: "sem mudança clara", trend: .same))
        #expect(SameEffortText.summary(unclear) == "2 s cabem na variação de um treino para outro.")
        #expect(SameEffortText.summary(try Self.progress(.threshold, .unclear, before: 250.1, now: 250.2)) == "O ritmo é o mesmo do começo do período.")
        #expect(!SameEffortText.decision(unclear).contains("Aqui a chance"))
    }

    @Test func gainShowsTheDifferenceOfTheShownPaces() throws {
        let faster = try Self.progress(.easy, .faster, before: 304.4, now: 295.6)
        #expect(SameEffortText.pace(faster.before) == "5:04")
        #expect(SameEffortText.pace(faster.now) == "4:56")
        #expect(SameEffortText.change(faster) == SameEffortLine(text: "8 s/km mais rápido", trend: .better))
        #expect(SameEffortText.decision(faster).contains("as 8 primeiras rodagens e as 8 últimas do período"))
        #expect(SameEffortText.decision(faster).contains("Aqui a chance de melhora é de 97%."))
    }

    @Test func missingWorkoutsAreCounted() throws {
        var short = try Self.progress(.easy, .insufficient, before: nil)
        short.runs = Array(short.runs.prefix(15))
        #expect(SameEffortText.summary(short) == "Falta 1 rodagem para comparar.")
        short.runs = Array(short.runs.prefix(10))
        #expect(SameEffortText.summary(short) == "Faltam 6 rodagens para comparar.")
        #expect(SameEffortText.change(short) == nil)
    }

    @Test func workoutsAtTheSamePaceSayWhyThereIsNoComparison() throws {
        var unmeasured = try Self.progress(.easy, .insufficient, before: nil, now: nil)
        unmeasured.beatsPerSpeed = nil
        #expect(SameEffortText.summary(unmeasured) == "Os ritmos dos seus treinos são parecidos demais para medir como a FC muda com eles.")
        #expect(SameEffortText.table(unmeasured).rows.allSatisfy { $0.values.last == EvolutionConstants.emptyValue })
        #expect(SameEffortChartBuilder.make(unmeasured).dots.isEmpty)
    }

    @Test func enduranceIsAStateAndNotAnEvolution() throws {
        var endurance = try #require(SameEffortFixtures.report(today: Self.today).endurance)
        endurance.typical = 1.2
        #expect(SameEffortText.fadeValue(endurance).value == "1%")
        #expect(SameEffortText.fadeState(endurance)?.text == "✓ você segura bem")
        endurance.typical = -0.6
        #expect(SameEffortText.fadeValue(endurance).value == "Sem perda")
        endurance.typical = 6.4
        #expect(SameEffortText.fadeState(endurance) == SameEffortLine(text: "o fôlego cai no fim", trend: .worse))
        endurance.typical = nil
        endurance.runs = Array(endurance.runs.prefix(3))
        #expect(SameEffortText.fadeState(endurance) == nil)
        #expect(SameEffortText.fadeSummary(endurance) == "Falta 1 longão de 15 km ou mais para medir.")
    }

    @Test func whatExplainsNeverRepeatsThePaceShownAbove() throws {
        #expect(EvolutionBlocks.sameEffortIndicators(SameEffortFixtures.report(today: Self.today)) == [.thresholdPace, .zone2Pace])
        #expect(EvolutionBlocks.sameEffortIndicators(.empty).isEmpty)
        #expect(EvolutionBlocks.sameEffortIndicators(SameEffortReport(progress: [try Self.progress(.easy, .unclear)], endurance: nil)) == [.zone2Pace])
    }

    @Test func pageTextsKeepThePercentSigns() throws {
        let report = SameEffortFixtures.report(today: Self.today)
        let endurance = try #require(report.endurance)
        for text in report.progress.map(SameEffortText.decision) + [SameEffortText.fadeDecision(endurance)] {
            #expect(!text.contains("(null)") && !text.contains("0x"))
        }
        #expect(SameEffortText.fadeLimit(endurance) == "Até 5% de perda é bom.")
    }

    @Test func indicatorsKeepThePaceWhenThereIsNoComparableWorkout() throws {
        #expect(EvolutionBlocks.gridIndicators(.empty) == [.thresholdPace, .zone2Pace, .vo2max, .fitness])
        #expect(EvolutionBlocks.gridIndicators(SameEffortFixtures.report(today: Self.today)) == [.vo2max, .fitness])
    }
}
