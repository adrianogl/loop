import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@MainActor @Suite struct PlanMenuModelTests {
    @Test func strengthAlwaysAppearsWithoutSubtitleWhenEmpty() {
        let links = PlanMenuModel.links(strengthPlan: nil, strengthEnded: false, strengthSessions: [])
        #expect(links == [
            PlanMenuLink(title: "Plano de força", subtitle: nil, route: .strengthPlan),
        ])
    }

    @Test func subtitlesSummarizeWhatIsReady() {
        let start = Day(year: 2026, month: 11, day: 30)
        let strength = StrengthPlan(objective: .mobility, sessions: [], start: start, validity: .untilDate(Day(year: 2027, month: 2, day: 15)), builder: .trainer)
        let links = PlanMenuModel.links(strengthPlan: strength, strengthEnded: false, strengthSessions: [])
        #expect(links.map(\.subtitle) == ["Mobilidade para corrida · até 15/02"])
        #expect(links.map(\.route) == [.strengthPlan])
    }

    @Test func previousCyclesOpenTheHistoryOnlyWhenThereAreCycles() {
        #expect(PlanMenuModel.previousCycles(0) == nil)
        #expect(PlanMenuModel.previousCycles(2) == PlanMenuLink(title: "Ciclos anteriores", subtitle: "2 ciclos", route: .history))
    }

    @Test func daysInARowBecomeARange() {
        var plan = TrainerMissedCardTests.plan()
        plan.structure = [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .easy, 6: .long, 7: .off]
        #expect(PlanMenuModel.days(plan, start: .monday) == "seg a sáb")
        plan.structure[3] = .off
        #expect(PlanMenuModel.days(plan, start: .monday) == "seg, ter, qui, sex, sáb")
    }

    @Test func publishTimeShowsTheHour() {
        #expect(PlanMenuModel.publishTime(minutes: 20 * 60) == "20:00")
        #expect(PlanMenuModel.publishTime(minutes: 7 * 60 + 30) == "07:30")
    }
}
