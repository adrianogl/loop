import Foundation
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor @Suite struct TrainerCycleRaceTextTests {
    private typealias T = TrainerCycleRaceText

    private static let cells = [
        TrainerWeekCell(
            id: 1, title: "", kilometers: "", detail: "", phase: .base, isCurrent: true, isPast: false, isRace: false,
            start: Day(iso: "2026-12-28")!, number: 1, phaseTitle: "base"
        ),
    ]

    @Test func placementNamesTheCycleOnlyWhenThereAreMany() {
        #expect(T.placement(.week(2, cycle: 2), continuous: true) == "cai na semana 2 do ciclo 2")
        #expect(T.placement(.week(8, cycle: 1), continuous: false) == "cai na semana 8 do ciclo")
        #expect(T.placement(.afterPlan, continuous: false) == "depois do fim do ciclo")
        #expect(T.placement(nil, continuous: true) == nil)
    }

    @Test func warningFollowsTheTaperOfTheDistance() {
        #expect(T.warning(RaceCycleNotice(taperWeeks: 2, action: .createPlan))
            == "Um plano de prova baixa os km nas duas últimas semanas, para você chegar descansado.")
        #expect(T.warning(RaceCycleNotice(taperWeeks: 1, action: .createPlan))
            == "Um plano de prova baixa os km na semana da prova, para você chegar descansado.")
        #expect(T.warning(RaceCycleNotice(taperWeeks: 2, action: .adjustWeek)) == "Dá para deixar esta semana mais leve em Ajustar a semana.")
        #expect(T.action(.createPlan) == "Criar plano de prova")
        #expect(T.action(.adjustWeek) == "Ajustar a semana")
    }

    @Test func eyebrowEndsWithTheRace() {
        #expect(TrainerPlanPageText.weekEyebrow(index: 1, total: 12, cells: Self.cells, race: "prova em 14 semanas") == "1 de 12 · base · prova em 14 semanas")
        #expect(TrainerPlanPageText.weekEyebrow(index: 1, total: 12, cells: Self.cells, race: nil) == "1 de 12 · base")
        #expect(TrainerPlanPageText.weekEyebrow(index: nil, total: 12, cells: [], race: "prova em 14 semanas") == "prova em 14 semanas")
    }

    @Test(arguments: [("2027-01-03", 14), ("2027-01-04", 13), ("2027-04-03", 1), ("2027-04-04", nil), ("2027-04-05", nil)] as [(String, Int?)])
    func goalCardCountsLikeTheRest(today: String, weeks: Int?) {
        #expect(TrainerModel.weeksToTarget(Day(iso: "2027-04-04")!, today: Day(iso: today)!) == weeks)
    }

    @Test func raceTomorrowIsNeverTwoWeeksAway() {
        #expect(TrainerModel.weeksToTarget(Day(iso: "2027-04-05")!, today: Day(iso: "2027-04-04")!) == 1)
    }

    @Test func eyebrowUsesThePlanRaceBeforeTheNextOne() {
        let today = Day(iso: "2026-12-28")!
        let near = RaceRecord(name: "Outra", day: "2027-02-07", distance: 10_000, goalSeconds: nil, priority: .a)
        let own = TrainerTarget(kind: .race, name: "Prova", date: Day(iso: "2027-04-04")!, distanceMeters: 15_000)
        #expect(T.raceDay(target: own, races: [near], today: today) == Day(iso: "2027-04-04")!)
        #expect(T.raceDay(target: TrainerTarget(kind: .text, name: "Ciclo"), races: [near], today: today) == Day(iso: "2027-02-07")!)
        #expect(T.raceDay(target: own, races: [near], today: Day(iso: "2027-04-05")!) == nil)
    }
}
