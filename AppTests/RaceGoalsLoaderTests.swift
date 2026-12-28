import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

@MainActor @Suite struct RaceGoalsLoaderTests {
    private static let today = Day(iso: "2026-12-28")!

    private static func container(raceDay: String, goal: Double?) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        container.mainContext.insert(RaceRecord(name: "Alvo", day: raceDay, distance: 15_000, goalSeconds: goal, priority: .a))
        container.mainContext.insert(GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400))
        try container.mainContext.save()
        return container
    }

    @Test func raceWithoutGoalStillAppears() throws {
        let goals = RaceGoalsLoader.read(container: try Self.container(raceDay: "2027-04-04", goal: nil), today: Self.today)
        #expect(goals.race?.name == "Alvo")
        #expect(goals.race?.goal == nil)
        #expect(goals.others.map(\.distanceKm) == [10])
    }

    @Test func raceWithGoalLeavesTheOtherGoals() throws {
        let goals = RaceGoalsLoader.read(container: try Self.container(raceDay: "2027-04-04", goal: 3_600), today: Self.today)
        let race = try #require(goals.race)
        #expect(race.goal?.targetSeconds == 3_600)
        #expect(!goals.others.contains { $0.id == race.id })
        #expect(goals.others.count == 1)
    }

    @Test func withoutFutureRaceOnlyTheGoalsRemain() throws {
        let goals = RaceGoalsLoader.read(container: try Self.container(raceDay: "2026-11-01", goal: 3_600), today: Self.today)
        #expect(goals.race == nil)
        #expect(goals.others.count == 1)
    }

    @Test func raceWithoutGoalHasPrediction() throws {
        let container = try TodayModelTests.store(withRace: true, goalSeconds: nil)
        let goals = RaceGoalsLoader.read(container: container, today: Day(iso: WorkoutDetailFixtures.day(WorkoutDetailFixtures.base))!)
        #expect(goals.race?.goal == nil)
        #expect(goals.race?.predictionSeconds != nil)
    }
}
