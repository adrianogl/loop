import Foundation
import GarminAPI
import Insights
import Reports
import Testing
import LoopCore
@testable import loop

@Suite struct TodayBlocksTests {
    private static let today = Day(iso: "2026-11-15")!

    private static func plan(_ title: String, day: Day = today) -> PlannedWorkout {
        PlannedWorkout(id: 1, day: day.iso, title: title, estimatedSeconds: 3_000, estimatedMeters: 10_000, steps: [])
    }

    private static func row(_ kind: TrainerDayKind, day: Day = today, strength: [TrainerStrengthLine] = []) -> TrainerDayRow {
        let workout = TrainerWorkout(day: day, kind: kind, title: "Treino", totalMeters: kind == .off ? 0 : 12_000, steps: [], rationale: "")
        return TrainerDayRow(workout: workout, status: .planned, run: nil, isChanged: false, strength: strength)
    }

    @Test func shownWeekClosesFromSundayToTuesday() {
        let sunday = WeeklyReportBuilder.shownWeek(today: Day(iso: "2026-11-15")!)
        #expect(sunday == ShownWeek(start: Day(iso: "2026-11-09")!, isCurrent: true, isClosed: true))
        let tuesday = WeeklyReportBuilder.shownWeek(today: Day(iso: "2026-11-17")!)
        #expect(tuesday == ShownWeek(start: Day(iso: "2026-11-09")!, isCurrent: false, isClosed: true))
        let friday = WeeklyReportBuilder.shownWeek(today: Day(iso: "2026-11-13")!)
        #expect(friday == ShownWeek(start: Day(iso: "2026-11-09")!, isCurrent: true, isClosed: false))
    }

    @Test func lastDayStaysOpenWhileItsRunIsPending() {
        let start = Day(iso: "2026-11-09")!
        let sunday = Day(iso: "2026-11-15")!
        let sessions = [
            PlannedSession(day: start.adding(days: 5), title: "Longão", kilometers: 18, kind: .long),
            PlannedSession(day: sunday, title: "Rodagem", kilometers: 6, kind: .easy),
        ]
        let long = ReportRun(title: "Longão", kilometers: 18, day: start.adding(days: 5).iso)
        let pending = WeeklyReportBuilder.report(start: start, isCurrent: true, runs: [long], plannedKm: nil, race: nil, sessions: sessions, today: sunday)
        #expect(!WeeklyReportBuilder.shownWeek(today: sunday, report: pending).isClosed)
        let easy = ReportRun(title: "Rodagem", kilometers: 6, day: sunday.iso)
        let done = WeeklyReportBuilder.report(start: start, isCurrent: true, runs: [long, easy], plannedKm: nil, race: nil, sessions: sessions, today: sunday)
        #expect(WeeklyReportBuilder.shownWeek(today: sunday, report: done).isClosed)
        let restDay = WeeklyReportBuilder.report(start: start, isCurrent: true, runs: [long], plannedKm: nil, race: nil, sessions: [sessions[0]], today: sunday)
        #expect(WeeklyReportBuilder.shownWeek(today: sunday, report: restDay).isClosed)
    }

    @Test func doneGarminPlansLeaveToday() {
        let plans = [Self.plan("Limiar"), Self.plan("Regenerativo")]
        #expect(TodayWorkoutPicker.pending(plans, doneTitles: []).map(\.title) == ["Limiar", "Regenerativo"])
        #expect(TodayWorkoutPicker.pending(plans, doneTitles: ["limiar"]).map(\.title) == ["Regenerativo"])
        #expect(TodayWorkoutPicker.pending(plans, doneTitles: ["Corrida da manhã"]).map(\.title) == ["Regenerativo"])
        #expect(TodayWorkoutPicker.pending(plans, doneTitles: ["Limiar", "Regenerativo"]).isEmpty)
    }

    @Test func doneTrainerRunLeavesToday() {
        let planned = Self.row(.threshold)
        let done = TrainerDayRow(workout: planned.workout, status: .done, run: TrainerRun(activityId: 9, day: Self.today, meters: 12_000, seconds: 3_600, kind: .tempo), isChanged: false)
        let pick = TodayWorkoutPicker.pick(garminToday: nil, trainerToday: done, garminTomorrow: nil, trainerTomorrow: Self.row(.easy, day: Self.today.adding(days: 1)))
        #expect(pick?.today == nil)
        #expect(pick?.tomorrow != nil)
    }

    @Test func garminPlanWinsOverTrainer() {
        let strength = [TrainerStrengthLine(id: UUID(), name: "Superiores", isDone: false)]
        let pick = TodayWorkoutPicker.pick(garminToday: Self.plan("Intervalado"), trainerToday: Self.row(.threshold, strength: strength), garminTomorrow: nil, trainerTomorrow: nil)
        #expect(pick?.today == .garmin(Self.plan("Intervalado")))
        #expect(pick?.tomorrow == nil)
        #expect(pick?.strength == strength)
    }

    @Test func trainerIsUsedWithoutGarminPlan() {
        let row = Self.row(.easy)
        let pick = TodayWorkoutPicker.pick(garminToday: nil, trainerToday: row, garminTomorrow: Self.plan("Longão"), trainerTomorrow: nil)
        #expect(pick?.today == .trainer(row))
        #expect(pick?.tomorrow == nil)
    }

    @Test func restDayShowsTomorrowPreferringGarmin() {
        let tomorrow = Self.today.adding(days: 1)
        let pick = TodayWorkoutPicker.pick(
            garminToday: nil, trainerToday: Self.row(.off),
            garminTomorrow: Self.plan("Rodagem", day: tomorrow), trainerTomorrow: Self.row(.easy, day: tomorrow)
        )
        #expect(pick?.today == nil)
        #expect(pick?.tomorrow == .garmin(Self.plan("Rodagem", day: tomorrow)))

        let trainerOnly = TodayWorkoutPicker.pick(garminToday: nil, trainerToday: Self.row(.off), garminTomorrow: nil, trainerTomorrow: Self.row(.easy, day: tomorrow))
        #expect(trainerOnly?.tomorrow == .trainer(Self.row(.easy, day: tomorrow)))

        let restAfterRest = TodayWorkoutPicker.pick(garminToday: nil, trainerToday: Self.row(.off), garminTomorrow: nil, trainerTomorrow: Self.row(.off, day: tomorrow))
        #expect(restAfterRest == TodayWorkoutPick(today: nil, tomorrow: nil))
    }

    @Test func nothingPlannedHidesTheCard() {
        #expect(TodayWorkoutPicker.pick(garminToday: nil, trainerToday: nil, garminTomorrow: nil, trainerTomorrow: nil) == nil)
        #expect(TodayWorkoutPicker.pick(garminToday: nil, trainerToday: nil, garminTomorrow: Self.plan("Longão"), trainerTomorrow: nil)?.tomorrow == .garmin(Self.plan("Longão")))
    }

    @Test func overloadLineListsOnlyFlaggedSignals() {
        let alert = OverloadAlert(days: 3, restingNow: 54, restingBase: 48, hrvNow: 60, hrvBase: 62, ratio: 1.42, restingHigh: true, hrvLow: false, loadHigh: true)
        #expect(OverloadText.headline(alert) == "Sobrecarga há 3 dias")
        #expect(OverloadText.flaggedLine(alert) == "FC de repouso 54 (base 48) · carga 1,4")
    }

    @Test func compactLastRunLine() {
        let run = LastRunSummary(
            activityId: 1, title: "Corrida", dateText: "sáb 14/11", kilometers: 12.7, paceSeconds: 275, averageHeartRate: 165,
            evolution: nil, evolutionOnDevice: false, notice: nil, score: 76, kind: .long, fadeKm: 11
        )
        #expect(LastRunBuilder.compactTitle(run) == "Longão 12,7 km")
        #expect(LastRunBuilder.compactLine(run, plannedKm: 19) == "4:35/km · FC 165 · queda no km 11 · 67% do plano")
        #expect(LastRunBuilder.compactLine(run, plannedKm: nil) == "4:35/km · FC 165 · queda no km 11")
    }

    @Test func lastRunDayIsRelativeOnlyWhenRecent() {
        let today = Day(iso: "2026-12-22")!
        var run = LastRunSummary(
            activityId: 1, title: "Corrida", dateText: "sáb 19/12", kilometers: 12.7, paceSeconds: 275, averageHeartRate: 165,
            evolution: nil, evolutionOnDevice: false, notice: nil, score: 76, kind: .long, fadeKm: nil
        )
        #expect(LastRunBuilder.relativeDay(run, today: today) == "sáb 19/12")
        run.day = today.adding(days: -1)
        #expect(LastRunBuilder.relativeDay(run, today: today) == "ontem")
        run.day = today
        #expect(LastRunBuilder.relativeDay(run, today: today) == "hoje")
        run.day = today.adding(days: -3)
        #expect(LastRunBuilder.relativeDay(run, today: today) == "sáb 19/12")
    }

    @Test func sameSessionListedTwiceCountsOnce() {
        let workout = PlannedWorkout(id: 1, day: "2026-12-22", title: "Limiar", estimatedSeconds: nil, estimatedMeters: 12_000, steps: [])
        var copy = workout
        copy.id = 2
        var other = workout
        other.id = 3
        other.title = "Rodagem"
        #expect(PlannedSessions.merge(garmin: [workout, copy, other], trainer: []).map(\.title) == ["Limiar", "Rodagem"])
    }

    @Test func workoutLinesJoinRestToTheBlock() {
        let steps = [
            PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 290, slowest: 304)),
            PlannedStep(kind: .other, repeats: 9, children: [
                PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 242, slowest: 248)),
                PlannedStep(kind: .rest, seconds: 60),
            ]),
            PlannedStep(kind: .cooldown, meters: 2_000),
        ]
        let lines = TodayWorkoutLineText.lines(steps, zones: nil)
        #expect(lines.map(\.title) == ["Aquecimento 3 km", "9 × 1 km", "Desaquecimento 2 km"])
        #expect(lines.map(\.details) == [["4:50–5:04"], ["4:02–4:08", "desc. 1 min"], []])
    }

    @Test func summaryShowsOnlyTheMainBlock() {
        let warmup = PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 290, slowest: 304))
        let series = PlannedStep(kind: .other, repeats: 9, children: [
            PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 242, slowest: 248)),
            PlannedStep(kind: .rest, seconds: 60),
        ])
        let easy = PlannedStep(kind: .active, meters: 12_000, target: .pace(fastest: 290, slowest: 304))
        #expect(TodayWorkoutLineText.summary([warmup, series, PlannedStep(kind: .cooldown, meters: 2_000)], zones: nil) == "9 × 1 km · 4:02–4:08 · desc. 1 min")
        #expect(TodayWorkoutLineText.summary([easy], zones: nil).hasSuffix("12 km · 4:50–5:04"))
        #expect(TodayWorkoutLineText.summary([], zones: nil).isEmpty)
    }

    @Test func loopSummaryTellsTheEasyAndTheHardPart() {
        func workout(_ kind: TrainerDayKind, _ steps: [TrainerStep], variant: TrainerVariant? = nil, pace: (Double, Double) = (290, 304)) -> TrainerWorkout {
            TrainerWorkout(
                day: Day(iso: "2026-12-22")!, kind: kind, title: "", totalMeters: 10_000, steps: steps, paceLow: pace.0, paceHigh: pace.1, rationale: "",
                variant: variant
            )
        }
        func summary(_ workout: TrainerWorkout) -> String { TodayWorkoutSummaryText.summary(workout) }
        let easy = TrainerStep(kind: .steady, meters: 7_000, paceLow: 290, paceHigh: 304)
        let warmup = TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 304)
        let strides = TrainerStep(kind: .work, repeats: 6, meters: 100, paceLow: 210, paceHigh: 220, method: .strides)
        let fast = TrainerStep(kind: .work, repeats: 6, meters: 500, paceLow: 232, paceHigh: 238)
        let race = TrainerStep(kind: .work, repeats: 3, meters: 3_000, paceLow: 252, paceHigh: 258, method: .racePace)
        let sprints = TrainerStep(kind: .work, repeats: 6, meters: 100)
        let tempo = TrainerStep(kind: .work, meters: 6_000, paceLow: 247, paceHigh: 253, method: .tempo)
        #expect(summary(workout(.easy, [easy])) == "4:50–5:04/km")
        #expect(summary(workout(.easy, [easy, strides], variant: .strides)) == "7 km a 4:50–5:04 + 6 × 100 m de strides")
        #expect(summary(workout(.easy, [easy, sprints], variant: .hillSprints)) == "7 km a 4:50–5:04 + 6 × 100 m em subida")
        #expect(summary(workout(.optionalEasy, [warmup, fast], variant: .fartlek)) == "3 km a 4:50–5:04 + 6 × 500 m a 3:52–3:58")
        #expect(summary(workout(.long, [easy, race], variant: .racePaceLong)) == "7 km a 4:50–5:04 + 3 × 3 km a 4:12–4:18")
        #expect(summary(workout(.threshold, [warmup, tempo], variant: .continuousTempo, pace: (247, 253))) == "6 km a 4:07–4:13")
    }

    @Test func weekBarsTellDoneTodayPlannedAndMissed() {
        let monday = Day(iso: "2026-12-21")!
        let today = monday.adding(days: 1)
        let sessions = [(0, 11.0), (1, 12.0), (2, 9.0)].map { PlannedSession(day: monday.adding(days: $0.0), title: "Rodagem", kilometers: $0.1, kind: .easy) }
        func bars(_ runs: [ReportRun], today: Day) -> [DSWeekBar] {
            TodayWeekBars.make(
                WeeklyReportBuilder.report(start: monday, isCurrent: true, runs: runs, plannedKm: nil, race: nil, sessions: sessions, today: today).days,
                strength: [monday: DSWeekStrength(title: "Treino A", minutes: 32, isDone: true), today: DSWeekStrength(title: "Treino B", minutes: 48, isDone: false)], today: today
            )
        }
        let done = bars([ReportRun(title: "", kilometers: 11.3, score: nil, day: monday.iso)], today: today)
        #expect(done.map(\.state) == [.done, .today, .planned, .off, .off, .off, .off])
        #expect(done.map(\.isToday) == [false, true, false, false, false, false, false])
        #expect(done[0].strength?.minutes == 32)
        #expect(done[2].strength == nil)
        #expect(done[0].accessibility.contains("feito 11,3 km"))
        #expect(done[0].accessibility.contains("força Treino A, feito 32 min"))
        #expect(done[1].accessibility.contains("força Treino B, planejado 48 min"))
        #expect(bars([], today: today)[0].state == .missed)
    }

    @Test func goalStandingTexts() {
        let day = Day(iso: "2026-12-22")!
        func goal(_ progress: GoalStandingProgress, target: Double? = 3_600, race: Bool = false) -> GoalStanding {
            GoalStanding(id: UUID(), distanceKm: 15, targetSeconds: target, race: race ? GoalStandingRace(name: "15K", day: day.adding(days: 103)) : nil, progress: progress)
        }
        let open = goal(.time(today: 3_713, target: 3_600), race: true)
        #expect(GoalStandingText.title(open) == "15 km em 1:00:00")
        #expect(GoalStandingText.status(open) == "faltam 1:53")
        #expect(GoalStandingText.today(open) == "hoje 1:01:53")
        #expect(GoalStandingText.countdown(open, today: day) == "prova em 103 dias")
        #expect(GoalStandingText.status(goal(.time(today: 3_590, target: 3_600)))?.contains("10 s abaixo da meta") == true)
        #expect(GoalStandingText.today(goal(.time(today: nil, target: 3_600))) == "sem previsão ainda")
        #expect(GoalStandingText.title(goal(.longRuns(met: 1, total: 4), target: nil)) == "15 km sem pausas")
        #expect(GoalStandingText.status(goal(.longRuns(met: 1, total: 4), target: nil)) == "1 de 4 longões")
    }
}
