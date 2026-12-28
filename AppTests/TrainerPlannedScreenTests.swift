import Insights
import LoopCore
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct TrainerPlannedScreenTests {
    private static let day = Day(year: 2026, month: 12, day: 22)
    private static let threshold = TrainerWorkout(
        day: day, kind: .threshold, title: "Limiar 12 km", totalMeters: 12_000,
        steps: [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 304),
            TrainerStep(kind: .work, repeats: 9, meters: 1_000, paceLow: 242, paceHigh: 248),
            TrainerStep(kind: .recovery, repeats: 8, meters: 0, restSeconds: 60),
        ],
        rationale: ""
    )

    @Test func headlineNamesTheDayOnlyWhenItIsClose() {
        #expect(TrainerDayScreenText.headline(Self.threshold, today: Self.day) == "Limiar 12 km hoje.")
        #expect(TrainerDayScreenText.headline(Self.threshold, today: Self.day.adding(days: -1)) == "Limiar 12 km amanhã.")
        #expect(TrainerDayScreenText.headline(Self.threshold, today: Self.day.adding(days: -3)) == "Limiar 12 km.")
        #expect(TrainerText.daySummary(Self.threshold) == "9 × 1 km no pace de limiar.")
    }

    @Test func numbersShowDistanceMinutesAndTheMainPart() {
        let items = TrainerDayScreenText.numbers(Self.threshold, estimate: RunTimeRange(fastest: 58.4 * 60, slowest: 60.6 * 60))
        #expect(items.map(\.value) == ["12 km", "58 min–1h01", "9 km", "4:02–4:08"])
        #expect(items.map(\.caption) == ["distância", "tempo previsto", "no limiar", "pace no limiar"])
    }

    @Test func continuousRunShowsThePaceOnlyInTheNumbers() {
        for kind in [TrainerDayKind.easy, .long] {
            var run = TrainerWorkout(
                day: Self.day, kind: kind, title: "", totalMeters: 22_000,
                steps: [TrainerStep(kind: .steady, meters: 22_000, paceLow: 293, paceHigh: 307)], paceLow: 293, paceHigh: 307, rationale: ""
            )
            #expect(TrainerText.daySummary(run) == nil)
            #expect(TrainerDayScreenText.numbers(run, estimate: nil).map(\.value) == ["22 km", "4:53–5:07"])
            run.paceLow = nil
            run.paceHigh = nil
            #expect(TrainerDayScreenText.numbers(run, estimate: nil).last?.value == "4:53–5:07")
        }
    }

    @Test func workoutWithoutPaceShowsNoPaceNumber() {
        let hills = TrainerWorkout(
            day: Self.day, kind: .vo2max, title: "", totalMeters: 8_000, steps: [TrainerStep(kind: .work, repeats: 8, meters: 200)], rationale: "", variant: .hills
        )
        #expect(TrainerDayScreenText.numbers(hills, estimate: nil).map(\.caption) == ["distância", "em subida"])
    }

    @Test func seriesBecomesOneStage() {
        let rows = TrainerStageText.rows(TrainerText.stepRows(Self.threshold), bands: [])
        #expect(rows.map(\.title) == ["Aquecimento, 3 km", "9 × 1 km no limiar"])
        #expect(rows.map(\.value) == ["4:50–5:04", "4:02–4:08"])
        #expect(rows[1].detail?.hasSuffix("1:00 parado entre eles") == true)
        #expect(rows.allSatisfy { !$0.isNested })
    }

    @Test func weekPaneSelectsTheDoneRunOfThePlannedDay() {
        let row = TrainerDayRow(workout: Self.threshold, status: .today, run: nil, isChanged: false)
        let planned = TrainerWeekPaneText.row(.workout(.planned(row)), selected: .day("2026-12-22"), today: Self.day, difficulty: nil)
        guard case .workout(let lane) = planned.content else {
            Issue.record("a corrida deveria abrir na linha de corrida")
            return
        }
        #expect(lane.day == Day(iso: "2026-12-22"))
        #expect(planned.route == .day("2026-12-22"))
        #expect(lane.meters == 12_000)
        #expect(planned.isSelected == true)
        #expect(!(TrainerWeekPaneText.row(.workout(.planned(row)), selected: .day("2026-12-23"), today: Self.day, difficulty: nil).isSelected ?? false))
    }
}
