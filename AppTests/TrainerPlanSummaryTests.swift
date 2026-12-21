import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@MainActor @Suite struct TrainerPlanSummaryTests {
    private let monday = Day(year: 2026, month: 11, day: 30)

    private func session(_ weekday: Int, source: TrainerStrengthSource, minutes: Int = 20, place: StrengthPlace = .home) -> TrainerStrengthSession {
        TrainerStrengthSession(weekday: weekday, group: .mobility, legLoad: .light, name: "S", source: source, intensity: .light, minutes: minutes, place: place)
    }

    private func week(_ index: Int) -> TrainerWeek {
        TrainerWeek(
            index: index, start: monday.adding(days: (index - 1) * 7), phase: .base, isRecovery: false,
            plannedMeters: 40_000, longMeters: 14_000, thresholdFocus: "", vo2Focus: ""
        )
    }

    private func plan() -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Meia maratona", date: Day(year: 2027, month: 1, day: 4), distanceMeters: 21_097, goalSeconds: 5_340),
            structure: [1: .off, 2: .threshold, 3: .easy, 4: .off, 5: .vo2max, 6: .long, 7: .off],
            paces: TrainerPaces(easy: 330, long: 300, threshold: 253, vo2max: 235),
            weeks: (1...14).map(week), workouts: [], versions: [],
            lightWeeks: [week(8).start], earlyLightWeeks: [week(12).start: .body],
            longMode: .continuous, outAndBack: true
        )
    }

    private func record(_ day: Day) -> TrainerSentRecord {
        TrainerSentRecord(workoutId: 1, signature: "x", day: day.iso, kind: .run)
    }

    private func date(_ day: Day, hour: Int, minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))!
    }

    @Test func runCardListsGoalDaysLongZonesAndLightWeeks() {
        let summary = TrainerPlanSummary.run(plan(), weekIndex: 6)
        #expect(summary.title == "Meia maratona · 4 de janeiro")
        #expect(summary.support == "Semana 6 de 14 · meta 1:29:00")
        #expect(summary.days == "ter, qua, sex, sáb")
        #expect(summary.long == "contínuo · ida e volta")
        #expect(summary.zones == "limiar 4:13/km")
        #expect(summary.lightWeeks == "S8, S12")
    }

    @Test func runCardWithoutWeekOrLightWeeks() {
        var plan = plan()
        plan.lightWeeks = []
        plan.earlyLightWeeks = [:]
        plan.target.goalSeconds = nil
        let summary = TrainerPlanSummary.run(plan, weekIndex: nil)
        #expect(summary.support == nil)
        #expect(summary.lightWeeks == "nenhuma")
    }

    @Test func strengthCardWithMFITShowsBothRows() {
        let strength = StrengthPlan(
            objective: .mobility, sessions: [session(2, source: .trainer, minutes: 15), session(4, source: .trainer)],
            start: monday, validity: .untilDate(Day(year: 2026, month: 12, day: 15)), builder: .trainer
        )
        let sessions = [session(1, source: .mfit), session(3, source: .mfit), session(5, source: .mfit)] + strength.sessions
        let summary = TrainerPlanSummary.strength(plan: strength, ended: false, sessions: sessions)
        #expect(summary.validity == "até 15/12")
        #expect(summary.title == "Mobilidade para corrida")
        #expect(summary.support == "MFIT continua em paralelo")
        #expect(summary.trainer == "ter, qui · 15–20 min · casa")
        #expect(summary.mfit == "seg, qua, sex · só leitura")
    }

    @Test func strengthCardWithoutMFITOrPlan() {
        let summary = TrainerPlanSummary.strength(plan: nil, ended: false, sessions: [])
        #expect(summary.validity == nil)
        #expect(summary.title == "Sem plano de força")
        #expect(summary.support == nil)
        #expect(summary.trainer == nil)
        #expect(summary.mfit == nil)
    }

    @Test func endedStrengthPlanSaysWhenItEnded() {
        let strength = StrengthPlan(
            objective: .prevention, sessions: [session(2, source: .trainer, place: .gym)], start: monday.adding(days: -28),
            validity: .weeks(2), builder: .trainer
        )
        let summary = TrainerPlanSummary.strength(plan: strength, ended: true, sessions: strength.sessions)
        #expect(summary.validity == "terminou \(StrengthPlanText.shortDate(strength.end))")
        #expect(summary.trainer == "ter · 20 min · academia")
    }

    @Test func watchCountsTheWorkoutsOfThePublishedWeek() {
        let saturday = monday.adding(days: 5)
        let records = [
            "a": record(monday), "b": record(monday.adding(days: 2)), "c": record(saturday),
            "d": record(monday.adding(days: -1)), "e": record(monday.adding(days: 7)),
        ]
        let summary = TrainerPlanSummary.watch(records: records, weekStart: monday, weekIndex: 3, isApple: false, sending: false)
        #expect(summary.device == "Garmin")
        #expect(summary.title == "Semana 3 no relógio")
        #expect(summary.support == "3 treinos · seg 30/11 a sáb 5/12")
        #expect(summary.nextPublish == "após o longão de sáb\nou às 20h")
        #expect(summary.note == "Só a semana atual fica no relógio, de segunda a sábado (domingo entra se tiver treino). A semana anterior sai da Garmin quando a nova é publicada.")
    }

    @Test func watchNextPublishFollowsThePostponedLong() {
        let summary = TrainerPlanSummary.watch(
            records: [:], weekStart: monday, weekIndex: 3, isApple: false, sending: false,
            lastRun: WeeklyPublishLastRun(day: monday.adding(days: 6), isLong: true, postponed: true)
        )
        #expect(summary.nextPublish == "após o longão de domingo\nou às 20h de domingo")
    }

    @Test func watchShowsSundayOnlyWhenItHasAWorkout() {
        let summary = TrainerPlanSummary.watch(
            records: ["a": record(monday.adding(days: 6))], weekStart: monday, weekIndex: nil, isApple: false, sending: true
        )
        #expect(summary.title == "Semana de 30/11 no relógio")
        #expect(summary.support == "1 treino · seg 30/11 a dom 6/12 · enviando…")
    }

    @Test func watchWithoutWorkoutsOnAppleWatch() {
        let summary = TrainerPlanSummary.watch(records: [:], weekStart: monday, weekIndex: 2, isApple: true, sending: false)
        #expect(summary.device == "Apple Watch")
        #expect(summary.support == "nenhum treino · seg 30/11 a sáb 5/12")
        #expect(summary.note == "Os treinos vão para o app Exercício do Apple Watch.")
    }

    @Test func appleWatchShowsWhatIsOnTheWatchAndTheNextPublishWithoutToggles() {
        let summary = TrainerPlanSummary.watch(records: [:], weekStart: monday, weekIndex: 2, isApple: true, sending: false)
        let rows = TrainerPlanSummary.watchRows(summary)
        #expect(rows.map(\.title) == ["No relógio", "Próxima publicação"])
        #expect(rows[0].value == summary.title)
        #expect(rows[0].detail == "nenhum treino · seg 30/11 a sáb 5/12")
        #expect(rows[1].value == summary.nextPublish)
        #expect(!TrainerPlanSummary.showsSendToggles(isApple: true))
        #expect(TrainerPlanSummary.showsSendToggles(isApple: false))
    }

    @Test func togglesReadTheSendSettings() {
        #expect(TrainerPlanSummary.toggles(TrainerSendSettings()) == TrainerWatchToggles(run: false, strength: false))
        #expect(TrainerPlanSummary.toggles(TrainerSendSettings(runFromTrainer: true, auto: .both)) == TrainerWatchToggles(run: true, strength: true))
        #expect(TrainerPlanSummary.toggles(TrainerSendSettings(runFromTrainer: false, auto: .both)) == TrainerWatchToggles(run: false, strength: true))
    }

    @Test func togglesWriteTheSendSettings() {
        let off = TrainerSendSettings()
        let strength = TrainerPlanSummary.settings(off, applying: TrainerWatchToggles(run: false, strength: true))
        #expect(strength.auto == .strength)
        #expect(!strength.runFromTrainer)
        let both = TrainerPlanSummary.settings(strength, applying: TrainerWatchToggles(run: true, strength: true))
        #expect(both.auto == .both)
        #expect(both.runFromTrainer)
        let runOff = TrainerPlanSummary.settings(both, applying: TrainerWatchToggles(run: false, strength: true))
        #expect(runOff.auto == .strength)
        #expect(!runOff.runFromTrainer)
        let manual = TrainerSendSettings(runFromTrainer: true, auto: nil, includesMFIT: true)
        let kept = TrainerPlanSummary.settings(manual, applying: TrainerWatchToggles(run: false, strength: true))
        #expect(kept.runFromTrainer)
        #expect(kept.includesMFIT == true)
    }

    @Test func togglingStartsFromTheStoredSettingsNotTheShownOnes() {
        let stored = TrainerSendSettings(runFromTrainer: true, auto: nil, includesMFIT: true)
        let strengthOn = TrainerPlanSummary.settings(stored, strength: true)
        #expect(strengthOn.auto == .strength)
        #expect(strengthOn.runFromTrainer)
        #expect(strengthOn.includesMFIT == true)
        let advisory = TrainerSendSettings(runFromTrainer: false, auto: .strength)
        let strengthOff = TrainerPlanSummary.settings(advisory, strength: false)
        #expect(strengthOff.auto == nil)
        #expect(!strengthOff.runFromTrainer)
        let runOn = TrainerPlanSummary.settings(TrainerSendSettings(runFromTrainer: false, auto: nil), run: true)
        #expect(runOn.auto == .run)
        #expect(runOn.runFromTrainer)
    }

    @Test func lightWeekUndoNamesTheWeek() {
        #expect(TrainerPlanScreenText.lightWeekDone(index: 7, marking: true) == "Semana 7 leve. Plano refeito dali em diante.")
        #expect(TrainerPlanScreenText.lightWeekDone(index: 7, marking: false) == "Semana 7 sem semana leve. Plano refeito dali em diante.")
        #expect(TrainerPlanScreenText.lightWeekDone(index: nil, marking: true) == "Esta semana leve. Plano refeito dali em diante.")
    }

    @Test func historyCountsChangesOfThisWeekOnly() {
        let versions = [
            TrainerVersion(number: 1, createdAt: date(monday, hour: 8, minute: 0), trigger: .created, summary: "", changes: []),
            TrainerVersion(number: 2, createdAt: date(monday.adding(days: -2), hour: 8, minute: 0), trigger: .strengthChanged, summary: "", changes: []),
            TrainerVersion(number: 3, createdAt: date(monday, hour: 9, minute: 0), trigger: .strengthChanged, summary: "", changes: []),
            TrainerVersion(number: 4, createdAt: date(monday.adding(days: 1), hour: 9, minute: 0), trigger: .strengthChanged, summary: "", changes: []),
        ]
        let summary = TrainerPlanSummary.history(versions: versions, weekStart: monday, hasCycleAnalysis: true, previousCycles: 2)
        #expect(summary.changes == "2 nesta semana")
        #expect(summary.changeCount == 2)
        #expect(summary.hasCycleAnalysis)
        #expect(summary.previousCycles == 2)
        #expect(TrainerPlanSummary.history(versions: [], weekStart: monday, hasCycleAnalysis: false, previousCycles: 0).changes == nil)
    }
}
