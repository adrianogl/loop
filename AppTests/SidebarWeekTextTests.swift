import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

struct SidebarWeekTextTests {
    @Test func workoutsCount() {
        let summary = SidebarWeekSummary(doneMeters: 18_400, plannedMeters: 42_600, doneWorkouts: 2, plannedWorkouts: 6, bars: [], next: nil)
        #expect(SidebarWeekText.workouts(summary) == "2 de 6 treinos")
    }

    @Test func nextWorkoutNamesTheDayAndDistance() {
        let today = Day(iso: "2026-12-22")!
        let workout = TrainerWorkout(day: today, kind: .threshold, title: "", totalMeters: 12_000, steps: [], rationale: "")
        #expect(SidebarWeekText.next(workout, today: today) == "Hoje · Limiar, 12 km")
    }

    @Test func menuNamesRacesAndGoals() {
        #expect(SidebarConstants.sections.map(SidebarConstants.title) == ["Hoje", "Plano", "Evolução", "Provas e metas", "Percursos"])
    }

    @Test func menuSplitsTheTargetRaceFromTheOtherGoals() throws {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(RaceRecord(name: "Alvo", day: "2027-04-04", distance: 15_000, goalSeconds: nil, priority: .a))
        context.insert(GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400))
        try context.save()

        let goals = RaceGoalsLoader.read(container: container, today: Day(iso: "2026-12-22")!)

        #expect(goals.race?.name == "Alvo")
        #expect(goals.race?.goal == nil)
        #expect(goals.others.map(\.distanceKm) == [10])
    }
}
