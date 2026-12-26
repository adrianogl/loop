import Foundation
import Testing
@testable import Insights

@Suite struct DetailedBlocksTests {
    private func analysis() throws -> DetailedAnalysis {
        try #require(thresholdBlockScenario().analysis())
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
}
