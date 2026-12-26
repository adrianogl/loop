import FITReader
import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct PlanDoneTableTests {
    private typealias F = PlanDoneFixtures

    private static func forecast(
        time: RunTimeRange? = RunTimeRange(fastest: 3_360, slowest: 3_480), heart: ClosedRange<Int>? = 162...170, effect: ClosedRange<Double>? = 3.6...3.9, load: Int? = 148,
        goal: PlannedGoalGap? = nil
    ) -> PlannedForecast {
        PlannedForecast(time: time, hasRests: false, heartRate: heart, progression: nil, repeatSize: nil, aerobicEffect: effect, load: load, goal: goal)
    }

    private static func done(seconds: Double? = 3_432, timer: Double? = nil, heart: Double? = 167, fade: Double? = nil, effect: Double? = 3.8, load: Double? = 156) -> PlanDoneFacts {
        PlanDoneFacts(
            check: CompletedCheck(kilometers: 10, paceSecondsPerKm: 253, averageHeartRate: heart, fadeSecondsPerKm: fade), movingSeconds: seconds, timerSeconds: timer ?? seconds,
            blocks: [], effect: TrainingEffectData(label: nil, aerobic: effect, anaerobic: nil, highZoneSeconds: nil, load: load)
        )
    }

    private static func row(_ table: PlanDoneTable?, _ kind: PlanDoneRowKind) -> PlanDoneRow? { table?.rows.first { $0.kind == kind } }

    private static func values(_ row: PlanDoneRow?) -> [String?] { [row?.planned, row?.done, row?.word] }

    @Test func insideTheRange() {
        let table = PlanDoneBuilder.table(Self.forecast(), done: Self.done())
        #expect(Self.values(Self.row(table, .time)) == ["56–58 min", "57:12", "dentro"])
        #expect(Self.values(Self.row(table, .heartRate)) == ["162–170", "167", "dentro"])
        #expect(Self.values(Self.row(table, .aerobicEffect)) == ["3,6–3,9", "3,8", "dentro"])
        #expect(Self.values(Self.row(table, .load)) == ["148", "156", "8 acima"])
    }

    @Test func aboveAndBelowTheRange() {
        let above = PlanDoneBuilder.table(Self.forecast(), done: Self.done(seconds: 3_610, heart: 173, effect: 4.1))
        #expect(above?.rows.prefix(3).map(\.word) == ["2 min acima", "3 acima", "0,2 acima"])
        let below = PlanDoneBuilder.table(Self.forecast(), done: Self.done(seconds: 3_320, heart: 158, effect: 3.5, load: 140))
        #expect(below?.rows.map(\.word) == ["40 s abaixo", "4 abaixo", "0,1 abaixo", "8 abaixo"])
    }

    @Test func singleValueIsEqualOrDistant() {
        let forecast = Self.forecast(time: RunTimeRange(fastest: 3_420, slowest: 3_420, approximate: true), effect: 3.8...3.8, load: 156)
        let table = PlanDoneBuilder.table(forecast, done: Self.done())
        #expect(Self.values(Self.row(table, .time)) == ["≈ 57 min", "57:12", "igual"])
        #expect(Self.values(Self.row(table, .aerobicEffect)) == ["3,8", "3,8", "igual"])
        #expect(Self.values(Self.row(table, .load)) == ["156", "156", "igual"])
    }

    @Test func timeCountsTheRestsWhenThePlanHasThem() {
        let forecast = PlannedForecast(
            time: RunTimeRange(fastest: 3_360, slowest: 3_480), hasRests: true, heartRate: nil, progression: nil, repeatSize: nil, aerobicEffect: nil, load: nil, goal: nil
        )
        let row = Self.row(PlanDoneBuilder.table(forecast, done: Self.done(seconds: 3_100, timer: 3_432)), .time)
        #expect(row?.title == "Tempo com os descansos")
        #expect(Self.values(row) == ["56–58 min", "57:12", "dentro"])
    }

    @Test func rowsWithoutDoneDisappearAndWithoutPlannedShowADash() {
        let table = PlanDoneBuilder.table(Self.forecast(heart: nil, load: nil), done: Self.done(effect: nil))
        #expect(table?.rows.map(\.kind) == [.time, .heartRate, .load])
        #expect(Self.values(Self.row(table, .load)) == [nil, "156", nil])
        #expect(PlanDoneBuilder.table(Self.forecast(), done: Self.done(heart: nil))?.rows.contains { $0.kind == .heartRate } == false)
        #expect(PlanDoneBuilder.table(Self.forecast(time: nil, heart: nil, effect: nil, load: nil), done: Self.done()) == nil)
    }

    @Test func endingOfAContinuousRun() {
        let word = { (fade: Double) in Self.values(Self.row(PlanDoneBuilder.table(Self.forecast(), done: Self.done(fade: fade)), .progression)) }
        #expect(word(-2) == ["sem cair", "sem cair", "igual"])
        #expect(word(4) == ["sem cair", "+4 s/km", "dentro"])
        #expect(word(9) == ["sem cair", "+9 s/km", "caiu no fim"])
    }

    @Test func goalFasterThanTheTargetKeepsTheDirection() {
        let row = Self.row(PlanDoneBuilder.table(Self.forecast(goal: PlannedGoalGap(kilometers: 10, paceSeconds: 265, gap: -10)), done: Self.done()), .goal)
        #expect(Self.values(row) == ["−10 s/km", "−12 s/km", "2 s mais rápido"])
    }

    @Test func spokenRowReadsAsASentence() {
        let row = PlanDoneRow(kind: .time, title: "Tempo", planned: "56–58 min", done: "57:12", word: "dentro")
        #expect(PlanDoneText.spoken(row) == "Tempo, previsto 56 a 58 min, realizado 57:12, dentro")
        let missing = PlanDoneRow(kind: .highZones, title: "Tempo em Z4–Z5", planned: nil, done: "24:10", word: nil)
        #expect(PlanDoneText.spoken(missing) == "Tempo em Z4 a Z5, sem previsão, realizado 24:10")
    }

    @Test func trainerThresholdFillsEveryRow() throws {
        let records = [F.record(F.thresholdRun(), name: "Limiar 10 km")] + F.similar("Limiar 9 km", F.similarThresholds)
        let table = try #require(try F.table(records, plan: .trainer(F.threshold), goals: [F.goal()]))
        #expect(table.rows.map(\.title) == [
            "Tempo", "FC média dos tiros", "Do primeiro ao último tiro", "Efeito aeróbico", "Carga do relógio", "Diferença para a meta de 10 km", "Efeito anaeróbico", "Tempo em Z4–Z5",
        ])
        #expect(Self.values(Self.row(table, .heartRate)) == ["162–170", "167", "dentro"])
        #expect(Self.values(Self.row(table, .progression)) == ["4:15 → 4:12", "4:15 → 4:11", "1 s mais rápido"])
        #expect(Self.values(Self.row(table, .aerobicEffect)) == ["3,6–3,9", "3,8", "dentro"])
        #expect(Self.values(Self.row(table, .load)) == ["148", "156", "8 acima"])
        #expect(Self.values(Self.row(table, .goal)) == ["13 s/km", "13 s/km", "igual"])
        #expect(Self.values(Self.row(table, .anaerobicEffect)) == [nil, "1,2", "efeito pequeno"])
        #expect(Self.row(table, .time)?.planned == RunTimeText.range(try #require(TrainerEngine.timeEstimate(F.threshold, fallback: F.easyBand))))
    }

    @Test func laterAndSameDayRunsStayOutOfTheForecast() throws {
        let earlier = F.record(F.thresholdRun(heartRate: 160), name: "Limiar 9 km", id: 2, daysAgo: 7, effect: 3.5, load: 100)
        let sameDay = F.record(F.thresholdRun(heartRate: 180), name: "Limiar 9 km", id: 3, daysAgo: 0, effect: 5, load: 400)
        let later = F.record(F.thresholdRun(heartRate: 180), name: "Limiar 9 km", id: 4, daysAgo: -7, effect: 5, load: 400)
        var moved = F.threshold
        moved.day = F.runDay.adding(days: 3)
        let table = try F.table([F.record(F.thresholdRun(), name: "Limiar 10 km"), earlier, sameDay, later], plan: .trainer(moved))
        #expect(Self.row(table, .load)?.planned == "100")
        #expect(Self.row(table, .aerobicEffect)?.planned == "3,5")
        #expect(Self.row(table, .heartRate)?.planned == "157–163")
    }

    @Test func withoutSimilarRunsOnlyThePlanFillsTheForecast() throws {
        let table = try F.table([F.record(WorkoutPageFixtures.easy, name: "Rodagem 10 km")], plan: .trainer(F.easy))
        #expect(Self.values(Self.row(table, .time)) == ["48–51 min", "49:42", "dentro"])
        #expect(Self.row(table, .heartRate)?.title == "FC média")
        #expect(Self.row(table, .heartRate)?.planned == nil)
        #expect(Self.row(table, .load)?.planned == nil)
        #expect(Self.row(table, .progression)?.title == "Ritmo no fim")
        #expect(Self.row(table, .goal) == nil)
    }

    @Test func garminPlanUsesTheSameNumbersOfThePlannedPage() throws {
        let plan = PlannedRunFixtures.plan("Rodagem 10 km", meters: 10_000, seconds: 3_000, steps: [PlannedStep(kind: .active, meters: 10_000, target: .pace(fastest: 290, slowest: 305))])
        let records = [F.record(WorkoutPageFixtures.easy, name: "Rodagem 10 km")] + F.similar("Rodagem 9 km", [(WorkoutPageFixtures.easy, 3.0, 120), (WorkoutPageFixtures.easy, 3.2, 130)])
        let table = try F.table(records, plan: .garmin(plan))
        #expect(Self.row(table, .time)?.planned == PlannedRunFixtures.page(plan).numbers.first { $0.caption == PlannedRunPageConstants.time }?.value)
        #expect(Self.row(table, .aerobicEffect)?.planned == "3,0–3,2")
        #expect(Self.row(table, .load)?.planned == "125")
        #expect(Self.row(table, .heartRate)?.planned == "150–154")
    }

    @Test func timedPlanFallsBackToTheEstimateOfTheWatch() {
        let plan = PlannedRunFixtures.plan("Rodagem", meters: 8_000, seconds: 2_700, steps: [PlannedStep(kind: .active, meters: 8_000)])
        #expect(PlannedRunPageBuilder.time(plan, easyBand: nil).map(RunTimeText.range) == "≈ 45 min")
    }

    @Test func freeRunHasNoTable() throws {
        let record = F.record(WorkoutPageFixtures.free, name: "")
        record.workoutName = nil
        record.structureData = nil
        #expect(try F.table([record], plan: .trainer(F.easy)) == nil)
    }

    @Test func trainerPlanKeepsTheSeriesAndTheTargets() {
        let plan = TrainerPlannedWorkoutBuilder.plan(F.threshold, estimate: nil)
        #expect(PlannedBriefingBuilder.kind(plan) == .intervals)
        #expect(plan.steps[1].repeats == 6)
        #expect(plan.steps[1].children == [PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 250, slowest: 256)), PlannedStep(kind: .rest, seconds: 60)])
        #expect(PlannedBriefingBuilder.paceTarget(plan)?.fast == 250)
    }

    @Test func planComesFromTheWorkoutThatWasRun() {
        let garmin = PlannedRunFixtures.easy
        let source = { (trainer: TrainerWorkout?, garmin: PlannedWorkout?, checked: Bool, name: String?) in
            PlanDoneSource.plan(trainer: trainer, garmin: garmin, checkedGarmin: checked, workoutName: name)
        }
        #expect(source(F.threshold, garmin, true, "Limiar 9 km") == .trainer(F.threshold))
        #expect(source(F.threshold, garmin, true, "Rodagem 10 km") == .garmin(garmin))
        #expect(source(F.threshold, nil, false, "Rodagem 10 km") == nil)
        #expect(source(F.threshold, nil, true, "Rodagem 10 km") == .trainer(F.threshold))
        #expect(source(nil, garmin, true, "Rodagem 10 km") == .garmin(garmin))
        #expect(source(nil, nil, true, "Rodagem 10 km") == nil)
    }
}
