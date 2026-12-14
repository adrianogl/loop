import Testing
import TrainingCore
@testable import Insights

@Suite struct TrainerLongPartsTests {
    private func longWorkout(blocks: Int) -> TrainerWorkout {
        var steps: [TrainerStep] = []
        for index in 0..<blocks {
            steps.append(TrainerStep(kind: .steady, meters: 2_000, paceLow: 288, paceHigh: 302))
            steps.append(TrainerStep(kind: .steady, meters: 1_000, paceLow: 283, paceHigh: 297))
            if index < blocks - 1 { steps.append(TrainerStep(kind: .recovery, meters: 0, restSeconds: 60)) }
        }
        return TrainerWorkout(
            day: Day(iso: "2026-12-12")!, kind: .long, title: "Longão 15 km", totalMeters: Double(blocks) * 3_000, steps: steps,
            paceLow: 283, paceHigh: 297, rationale: ""
        )
    }

    @Test func splitsEachBlockByPace() {
        let parts = TrainerEngine.blockParts(of: longWorkout(blocks: 5))

        #expect(parts.count == 5)
        #expect(parts.allSatisfy { $0.map(\.meters) == [2_000, 1_000] })
    }

    @Test func changeDescriptionShowsThePartsAndTheWholeRange() {
        #expect(TrainerEngine.describe(longWorkout(blocks: 5)) == "5 × (2 + 1 km), parado 1:00 a 4:43–5:02/km")
    }

    @Test func mergesStepsWithTheSamePace() {
        let steps = [
            TrainerStep(kind: .steady, meters: 1_500, paceLow: 300, paceHigh: 310),
            TrainerStep(kind: .steady, meters: 1_500, paceLow: 300, paceHigh: 310),
            TrainerStep(kind: .recovery, meters: 0, restSeconds: 60),
            TrainerStep(kind: .steady, meters: 3_000, paceLow: 300, paceHigh: 310),
        ]
        let workout = TrainerWorkout(day: Day(iso: "2026-12-12")!, kind: .long, title: "Longão 6 km", totalMeters: 6_000, steps: steps, rationale: "")

        #expect(TrainerEngine.blocksSummary(of: workout) == "2 × 3 km")
    }
}
