import Foundation
import Testing
@testable import Insights

@Suite struct DetailedBlocksTests {
    private func analysis() throws -> DetailedAnalysis {
        try #require(thresholdBlockScenario().analysis())
    }

    private func facts(_ part: DetailedCoachPart) throws -> [String] {
        try DetailedCoach.sections(for: analysis()).first { $0.part == part }?.facts ?? []
    }

    @Test func blockWorkoutHasNoWholeRunFadeOrDrift() throws {
        let analysis = try analysis()

        #expect(analysis.kind == .tempo)
        #expect(analysis.fadeKm == nil)
        #expect(analysis.kpis.fadeKm == nil)
        #expect(analysis.kpis.fadeKmAverage == nil)
        #expect(analysis.kpis.driftPercent == nil)
        #expect(analysis.kpis.driftAverage == nil)
        #expect(analysis.finding(.fadeKm) == nil)
        #expect(analysis.finding(.hrDrift) == nil)
    }

    @Test func kpisCompareBlockPaceAndHeartRateWithSimilarSessions() throws {
        let kpis = try analysis().kpis

        #expect(kpis.workPace == 248)
        #expect(kpis.workPaceAverage == 250)
        #expect(kpis.workHeartRateAverage == 170)
        let heartRate = try #require(kpis.workHeartRate)
        #expect(heartRate > 166 && heartRate < 170)
    }

    @Test func workoutFactsDescribeEachBlockAndRecovery() throws {
        let facts = try facts(.workout)

        #expect(facts.contains("Você fez 6,0 de 6,0 km de trabalho nos blocos."))
        #expect(facts.contains("Aquecimento: 3,0 km a 4:55/km, FC média de 140 bpm."))
        #expect(facts.contains("Bloco 1: 3,0 km a 4:09/km, alvo de 4:04 a 4:10/km, no alvo, FC média de 166 e máxima de 172 bpm."))
        #expect(facts.contains("Bloco 3: 1,0 km a 4:04/km, alvo de 4:04 a 4:10/km, no alvo, FC média de 170 e máxima de 176 bpm."))
        #expect(facts.contains("Na recuperação 1, a FC caiu de 172 para 140 bpm, 32 bpm a menos."))
        #expect(facts.contains("Na recuperação 2, a FC caiu de 174 para 142 bpm, 32 bpm a menos."))
        #expect(facts.contains("No bloco 1, a última volta saiu a 4:18/km, 13 s/km mais lenta que a mediana das voltas do bloco (4:05/km)."))
    }

    @Test func workoutFactsLeaveOutWholeRunAverages() throws {
        let facts = try facts(.workout)

        #expect(!facts.contains { $0.hasPrefix("O pace médio foi") })
        #expect(!facts.contains { $0.contains("do primeiro ao último km") })
        #expect(!facts.contains { $0.hasPrefix("Do km") })
    }

    @Test func contextComparesBlocksInsteadOfFade() throws {
        let facts = try facts(.context)

        #expect(facts.contains("O pace nos blocos foi de 4:08/km; nos parecidos, a média foi 4:10/km."))
        #expect(!facts.contains { $0.contains("começou a cair") || $0.contains("deriva") })
    }
}
