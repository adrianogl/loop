import Insights
import SwiftUI
import Testing
import TrainingCore
@testable import loop

@MainActor
@Suite struct TrainerRunStatsTests {
    private func run(pauses: Int?, crossings: Int?) -> TrainerRun {
        TrainerRun(
            activityId: 1, day: Day(year: 2026, month: 12, day: 7), meters: 9_004, seconds: 2_710, kind: .easy, averageHeartRate: 142,
            pauses: pauses, crossingStops: crossings
        )
    }

    @Test func crossingLineShowsOnlyWhenThereWasACrossingStop() {
        let labels = TrainerRunStats.items(run(pauses: 0, crossings: 2)).map(\.0)
        #expect(Array(labels.suffix(2)) == ["Pausas", "Paradas em cruzamento"])
        #expect(TrainerRunStats.items(run(pauses: 0, crossings: 2)).last?.1 == "2")
        #expect(!TrainerRunStats.items(run(pauses: 1, crossings: 0)).map(\.0).contains("Paradas em cruzamento"))
        #expect(!TrainerRunStats.items(run(pauses: 1, crossings: nil)).map(\.0).contains("Paradas em cruzamento"))
    }

    @Test func snapshot() throws {
        let card = VStack(alignment: .leading, spacing: 6) { TrainerRunStats(run: run(pauses: 0, crossings: 2)) }.brandCard()
        try TrainerDaysVolumeSnapshotTests.save(card, name: "trainer-run-crossings")
    }
}
