import Insights
import LoopCore
import Testing
@testable import loop

@MainActor @Suite struct TrainerRenewalChoiceTextTests {
    private typealias T = TrainerRenewalChoiceText
    private let first = Day(year: 2027, month: 3, day: 29)
    private let history = TrainerHistory(runs: [])

    @Test func fewerRunsSaysWhichDayLeavesAndTheNewVolume() throws {
        let plan = TrainerRenewalChoiceFixtures.plan(verdict: .keep, first: first)
        guard case .fewerRuns(let fewer)? = TrainerEngine.renewalOffer(plan, history: history, today: first) else {
            Issue.record("sem oferta")
            return
        }
        #expect(T.change(fewer) == "Mudar para cinco corridas")
        #expect(T.needed(try #require(plan.cycleRecords.last?.missedRuns)) == "Para subir, faça pelo menos 65 das 72 corridas do ciclo.")
        #expect(T.preview(fewer, startMeters: 72_000, peakMeters: 85_000)
            == "Com cinco corridas, sai a rodagem de quarta. O volume fica em 63 km por semana, no lugar de 72 a 85 km: é o que cabe em cinco corridas.")
        let applied = TrainerEngine.choosingRenewal(plan, option: .fewerRuns, history: history, today: first, now: .now)
        let choice = try #require(TrainerEngine.currentRenewalChoice(applied))
        #expect(T.chosen(choice, plan: applied) == "O ciclo tem cinco corridas por semana, sem a rodagem de quarta.")
        #expect(T.fewerRunsHeadline(applied) == "com cinco corridas, o pico fica em 63 km")
    }

    @Test func theEasyWeekShowsTheNewDate() throws {
        let plan = TrainerRenewalChoiceFixtures.plan(verdict: .decrease, first: first)
        guard case .easyWeek(let offer)? = TrainerEngine.renewalOffer(plan, history: history, today: first) else {
            Issue.record("sem oferta")
            return
        }
        #expect(T.offer(offer).hasSuffix("Com ela, o ciclo começa em 05/04."))
        let applied = TrainerEngine.choosingRenewal(plan, option: .easyWeek, history: history, today: first, now: .now)
        let choice = try #require(TrainerEngine.currentRenewalChoice(applied))
        #expect(T.chosen(choice, plan: applied) == "A semana só de rodagem vem antes. O ciclo começa em 05/04.")
        let week = applied.week(covering: first)
        #expect(TrainerPlanPageText.weekHeadline(week) == "Semana de rodagem.")
        #expect(TrainerCyclesText.cardTitle(applied, week: week) == "Ciclo 2 · semana de rodagem")
    }
}
