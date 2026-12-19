import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerLongBlocksTextTests {
    private func workout(blocks: [Double]) -> TrainerWorkout {
        var steps: [TrainerStep] = []
        for (index, size) in blocks.enumerated() {
            steps.append(TrainerStep(kind: .steady, meters: 2_000, paceLow: 305, paceHigh: 315))
            steps.append(TrainerStep(kind: .steady, meters: size - 2_000, paceLow: 300, paceHigh: 310))
            if index < blocks.count - 1 { steps.append(TrainerStep(kind: .recovery, meters: 0, restSeconds: 60)) }
        }
        return TrainerWorkout(
            day: Day(iso: "2026-11-28")!, kind: .long, title: "Longão 20 km em blocos", totalMeters: blocks.reduce(0, +), steps: steps,
            paceLow: 300, paceHigh: 310, rationale: ""
        )
    }

    @Test func groupsEqualBlocksIntoASeriesWithTheStandingPause() {
        let rows = TrainerText.stepRows(workout(blocks: [4_000, 4_000, 4_000, 4_000, 4_000]))
        #expect(rows.map(\.title) == ["5×", "Longão", "Longão", "Pausa parada · água e gel"])
        #expect(rows.map(\.detail) == ["", "2 km · 5:05–5:15/km", "2 km · 5:00–5:10/km", "1:00"])
        #expect(rows[0].isHeader)
        #expect(rows[1].isNested && rows[2].isNested && rows[3].isNested)
    }

    @Test func keepsUnequalBlocksAsSeparateRows() {
        let rows = TrainerText.stepRows(workout(blocks: [7_000, 7_000, 6_000]))
        #expect(rows.map(\.title) == ["2×", "Longão", "Longão", "Pausa parada · água e gel", "Longão", "Longão"])
        #expect(rows.map(\.isNested) == [false, true, true, true, false, false])
        #expect(rows.map(\.detail).suffix(2) == ["2 km · 5:05–5:15/km", "4 km · 5:00–5:10/km"])
        let two = TrainerText.stepRows(workout(blocks: [14_000, 6_000]))
        #expect(two.map(\.title) == ["Longão", "Longão", "Pausa parada · água e gel", "Longão", "Longão"])
    }

    @Test func buildsTheShapeWithOneRestBarPerPause() {
        let bars = TrainerText.shapeBars(workout(blocks: [10_000, 10_000]).steps)
        #expect(bars.filter(\.isRest).count == 1)
        #expect(bars.filter { !$0.isRest }.map(\.meters) == [2_000, 8_000, 2_000, 8_000])
    }

    @Test func dayLineShowsThePartsOfEachBlock() {
        #expect(TrainerText.dayLine(workout(blocks: [3_000, 3_000, 3_000, 3_000, 3_000])).detail == "5 × (2 + 1 km) a 5:00–5:15")
        #expect(TrainerText.dayLine(workout(blocks: [7_000, 7_000, 6_000])).detail == "2 × (2 + 5 km) + (2 + 4 km) a 5:00–5:15")
    }

    @Test func dayLineShowsTheFastFinishAndTheProgressive() {
        let day = Day(iso: "2026-12-19")!
        let fastFinish = TrainerWorkout(
            day: day, kind: .long, title: "Longão 18 km", totalMeters: 18_000,
            steps: [TrainerStep(kind: .steady, meters: 15_000, paceLow: 290, paceHigh: 304), TrainerStep(kind: .steady, meters: 3_000, paceLow: 263, paceHigh: 269)],
            paceLow: 290, paceHigh: 304, rationale: ""
        )
        var steps = [TrainerStep(kind: .steady, meters: 14_000, paceLow: 290, paceHigh: 304)]
        for pace in [287.0, 280, 273, 266] { steps.append(TrainerStep(kind: .steady, meters: 1_000, paceLow: pace - 3, paceHigh: pace + 3)) }
        let progressive = TrainerWorkout(day: day, kind: .long, title: "Longão 18 km", totalMeters: 18_000, steps: steps, paceLow: 290, paceHigh: 304, rationale: "")
        let continuous = TrainerWorkout(
            day: day, kind: .long, title: "Longão 18 km", totalMeters: 18_000, steps: [TrainerStep(kind: .steady, meters: 18_000, paceLow: 290, paceHigh: 304)],
            paceLow: 290, paceHigh: 304, rationale: ""
        )

        #expect(TrainerText.dayLine(fastFinish).detail == "15 km a 4:50–5:04 + 3 km a 4:23–4:29")
        #expect(TrainerText.dayLine(progressive).detail == "14 km a 4:50–5:04 + 4 km progressivo até 4:26")
        #expect(TrainerText.dayLine(continuous).detail == "4:50–5:04/km")
    }

    @Test func sameRangeStepsStayInOneRow() {
        let steps = [
            TrainerStep(kind: .steady, meters: 3_000, paceLow: 300, paceHigh: 310),
            TrainerStep(kind: .recovery, meters: 0, restSeconds: 60),
            TrainerStep(kind: .steady, meters: 3_000, paceLow: 300, paceHigh: 310),
        ]
        let plain = TrainerWorkout(
            day: Day(iso: "2026-11-28")!, kind: .long, title: "Longão 6 km", totalMeters: 6_000, steps: steps, paceLow: 300, paceHigh: 310, rationale: ""
        )
        #expect(TrainerText.stepRows(plain).map(\.detail) == ["", "3 km · 5:00–5:10/km", "1:00"])
        #expect(TrainerText.dayLine(plain).detail == "2 × 3 km a 5:00–5:10")
    }

    @Test func writesTheStageCaptionAndTheSuggestion() {
        #expect(TrainerText.longStageCaption(stage: 1) == "etapa 1 de 4 · o próximo longão bom avança")
        #expect(TrainerText.longStageCaption(stage: 4) == "etapa 4 de 4 · o próximo longão bom leva ao contínuo")
        #expect(TrainerText.longSuggestion(TrainerLongSuggestion(flagged: 3, total: 4)) == "Sugerido: pausas ou queda de pace em 3 dos últimos 4 longões.")
    }
}
