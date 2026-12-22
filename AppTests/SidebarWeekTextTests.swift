import Foundation
import Testing
@testable import loop

struct SidebarWeekTextTests {
    @Test func textsRoundToWholeKilometers() {
        let summary = SidebarWeekSummary(doneMeters: 18_400, plannedMeters: 42_600, doneWorkouts: 2, plannedWorkouts: 6, next: nil)
        #expect(SidebarWeekText.kilometers(summary) == "18 de 43 km")
        #expect(SidebarWeekText.workouts(summary) == "2 de 6 treinos")
    }

    @Test func menuNamesRacesAndGoals() {
        #expect(SidebarConstants.sections.map(SidebarConstants.title) == ["Hoje", "Plano", "Evolução", "Provas e metas"])
    }

    @Test func progressStaysBetweenZeroAndOne() {
        #expect(SidebarWeekSummary(doneMeters: 50_000, plannedMeters: 40_000, doneWorkouts: 6, plannedWorkouts: 6, next: nil).progress == 1)
        #expect(SidebarWeekSummary(doneMeters: 5_000, plannedMeters: 0, doneWorkouts: 1, plannedWorkouts: 0, next: nil).progress == 0)
        #expect(SidebarWeekSummary(doneMeters: 10_000, plannedMeters: 40_000, doneWorkouts: 1, plannedWorkouts: 6, next: nil).progress == 0.25)
    }
}
