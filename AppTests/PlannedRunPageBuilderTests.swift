import GarminAPI
import Insights
import LoopCore
import Testing
@testable import loop

@Suite struct PlannedRunPageBuilderTests {
    private typealias F = PlannedRunFixtures

    @Test func thresholdOpensLikeTheTrainerWorkout() throws {
        let page = F.page(F.threshold)

        #expect(page.title == "Limiar 10 km.")
        #expect(page.summary == "6 × 1 km no limiar.")
        #expect(page.origin == "Do seu treinador, pela Garmin")
        #expect(page.numbers.map(\.value) == ["10 km", "56–58 min", "6 km", "4:10–4:16"])
        #expect(page.numbers.map(\.caption) == ["distância", "tempo previsto", "no limiar", "pace no limiar"])
        #expect(page.stages.map(\.title) == ["Aquecimento, 2 km", "6 × 1 km no limiar", "Desaquecimento, 2 km"])
        #expect(page.stages[1].value == "4:10–4:16")
        #expect(page.stages[1].detail == "Z4 · 2:00 parado entre eles")
        #expect(page.stages[1].valueDetail?.hasPrefix("FC ") == true)
        #expect(page.bars.count == 13)
        #expect(page.bars.filter(\.isRest).count == 5)
        #expect(try #require(page.difficulty).plannedIntensity == .hard)
    }

    @Test func titleSaysWhenTheWorkoutIsTodayOrTomorrow() {
        #expect(F.page(F.threshold, today: F.day).title == "Limiar 10 km hoje.")
        #expect(F.page(F.threshold, today: F.day.adding(days: -1)).title == "Limiar 10 km amanhã.")
    }

    @Test func workoutWithoutTargetShowsNoPaceZoneOrLoad() {
        let page = F.page(F.withoutPace)

        #expect(page.title == "Intervalado.")
        #expect(page.summary == "8 × 400 m.")
        #expect(page.difficulty == nil)
        #expect(page.stages.map(\.title) == ["Aquecimento, 2 km", "8 × 400 m", "Desaquecimento, 2 km"])
        #expect(page.stages.allSatisfy { $0.zone == nil && $0.value == nil && $0.valueDetail == nil })
        #expect(page.numbers.last?.caption == "nos blocos")
        #expect(page.reason.pace == "O treino não traz ritmo.")
    }

    @Test func continuousRunShowsThePace() {
        let page = F.page(F.easy)

        #expect(page.title == "Rodagem 10 km.")
        #expect(page.summary == nil)
        #expect(page.numbers.last?.value == "4:52–5:06")
        #expect(page.numbers.map(\.caption) == ["distância", "tempo previsto", "pace"])
        #expect(page.stages.map(\.title) == ["Ritmo constante, 10 km"])
        #expect(page.bars.count == 1)
    }

    @Test func raceKeepsTheNameThatCameFromGarmin() {
        #expect(F.page(F.race).title == "Prova 21 km.")
    }

    @Test func stridesStayInOneRowWithTheirNote() {
        let page = F.page(F.strides)

        #expect(page.stages.map(\.title) == ["Ritmo constante, 9,4 km", "Strides 6 × 100 m"])
        #expect(page.stridesNote == TodayConstants.stridesClosingNote)
        #expect(page.numbers.last?.caption == "pace")
    }

    @Test func heartRateTargetShowsTheSentRange() {
        let page = F.page(F.series("Limiar", count: 3, meters: 2_000, target: .heartRate(low: 161, high: 168), rest: 120, easy: nil))

        #expect(page.stages[1].valueDetail == "FC 161–168")
        #expect(page.stages[1].value == nil)
        #expect(page.reason.pace == "O treino não traz ritmo, só a faixa de FC.")
    }

    @Test func timedAndOpenStepsKeepTheirSize() {
        let page = F.page(F.plan("VO2", meters: nil, seconds: 1_800, steps: [
            PlannedStep(kind: .warmup),
            PlannedStep(kind: .other, repeats: 5, children: [PlannedStep(kind: .active, seconds: 180, target: .zone(5)), PlannedStep(kind: .recovery, seconds: 90)]),
            PlannedStep(kind: .cooldown, seconds: 600),
        ]))

        #expect(page.title == "VO2.")
        #expect(page.summary == "5 × 3 min em VO2.")
        #expect(page.stages.map(\.title) == ["Aquecimento", "5 × 3 min em VO2", "Desaquecimento, 10 min"])
        #expect(page.stages[1].detail == "Z5 · 1:30 andando ou trotando leve entre eles")
        #expect(page.numbers.last?.value == "15 min")
        #expect(page.difficulty == nil)
    }

    @Test func openRestInsideTheSeriesIsLeftOut() {
        var plan = F.threshold
        plan.steps[1].children[1] = PlannedStep(kind: .rest)

        #expect(F.page(plan).stages[1].detail == "Z4")
    }

    @Test func workoutSentByTheLoopTrainerUsesItsOwnReason() {
        let reason = TrainerReason(purpose: "a", format: "b", pace: "c")
        let page = F.page(F.threshold, trainer: PlannedTrainerDay(reason: reason, method: .cruiseIntervals, difficulty: nil))

        #expect(page.origin == "Do treinador do loop, pela Garmin")
        #expect(page.reason == reason)
        #expect(page.method == .cruiseIntervals)
    }
}
