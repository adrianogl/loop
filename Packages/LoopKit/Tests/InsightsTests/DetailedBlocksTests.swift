import Foundation
import Testing
@testable import Insights

@Suite struct DetailedBlocksTests {
    private func analysis() throws -> DetailedAnalysis {
        try #require(thresholdBlockScenario().analysis())
    }

    private func facts() throws -> [String] {
        try DetailedCoach.facts(for: analysis())
    }

    @Test func blockWorkoutHasNoWholeRunFadeOrDrift() throws {
        let analysis = try analysis()

        #expect(analysis.kind == .tempo)
        #expect(analysis.fadeKm == nil)
        #expect(analysis.kpis.driftPercent == nil)
        #expect(analysis.kpis.driftAverage == nil)
        #expect(analysis.finding(.fadeKm) == nil)
        #expect(analysis.finding(.hrDrift) == nil)
    }

    @Test func comparisonUsesTheBlocks() throws {
        let analysis = try analysis()
        let comparison = try #require(analysis.comparison)

        #expect(comparison.usesBlocks)
        #expect(comparison.metric(.pace)?.value == 248)
        #expect(comparison.metric(.pace)?.average == 250)
        #expect(comparison.metric(.heartRate)?.average == 170)
        #expect(comparison.headline.primary == "FC mais baixa que nos seus limiares.")
        #expect(comparison.headline.secondary == "167 bpm nos blocos, contra 170 de média.")
        #expect(analysis.similar.map { $0.pace?.rounded() } == [250, 250])
    }

    @Test func timedRestsDoNotHideThePlannedDistance() throws {
        let distance = try #require(analysis().comparison?.metric(.distance))

        #expect(distance.planned == 9)
        #expect(distance.tone == .better)
    }

    @Test func kilometersFollowTheBlocks() throws {
        let rows = try analysis().kilometers(paces: nil)

        #expect(rows.map(\.segment) == [.warmup, .warmup, .warmup, .work, .work, .work, .work, .work, .work])
        #expect(rows.map(\.zone) == [2, 2, 2, 4, 4, 4, 4, 4, 4])
        #expect(rows.filter(\.hasBreak).map(\.id) == [7, 9])
    }

    @Test func workoutFactsDescribeEachBlockAndRecovery() throws {
        let facts = try facts()

        #expect(facts.contains("Você fez 6,0 de 6,0 km de trabalho nos blocos."))
        #expect(facts.contains("Aquecimento: 3,0 km a 4:55/km, FC média de 140 bpm."))
        #expect(facts.contains("Bloco 1: 3,0 km a 4:09/km, alvo de 4:04 a 4:10/km, no alvo, FC média de 166 e máxima de 172 bpm."))
        #expect(facts.contains("Bloco 3: 1,0 km a 4:04/km, alvo de 4:04 a 4:10/km, no alvo, FC média de 170 e máxima de 176 bpm."))
        #expect(facts.contains("Na recuperação 1, a FC caiu de 172 para 140 bpm, 32 bpm a menos."))
        #expect(facts.contains("Na recuperação 2, a FC caiu de 174 para 142 bpm, 32 bpm a menos."))
        #expect(facts.contains("No bloco 1, a última volta saiu a 4:18/km, 13 s/km mais lenta que a mediana das voltas do bloco (4:05/km)."))
    }

    @Test func workoutFactsLeaveOutWholeRunAverages() throws {
        let facts = try facts()

        #expect(!facts.contains { $0.hasPrefix("O pace médio foi") })
        #expect(!facts.contains { $0.contains("do primeiro ao último km") })
        #expect(!facts.contains { $0.hasPrefix("Do km") })
    }
}
