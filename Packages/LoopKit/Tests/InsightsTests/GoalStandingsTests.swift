import Foundation
import LoopCore
import Storage
import SwiftData
import Testing
@testable import Insights

@Suite struct GoalStandingsTests {
    private let today = Day(iso: "2026-12-22")!

    private func race(_ name: String, day: String, meters: Double, goal: Double?, priority: RacePriority = .c) -> RaceRecord {
        RaceRecord(name: name, day: day, distance: meters, goalSeconds: goal, priority: priority)
    }

    @Test func targetRaceComesFirstAndRacesWithoutGoalStayOut() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        context.insert(race("Perto", day: "2027-01-10", meters: 5_000, goal: 1_200))
        context.insert(race("Alvo", day: "2027-04-04", meters: 15_000, goal: 3_600, priority: .a))
        context.insert(race("Sem meta", day: "2027-02-01", meters: 10_000, goal: nil))
        context.insert(race("Passada", day: "2026-11-01", meters: 10_000, goal: 2_400))
        context.insert(GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400))
        try context.save()

        let standings = try goalStandings(context: context, today: today)

        #expect(standings.map { $0.race?.name } == ["Alvo", "Perto", nil])
        #expect(standings.map(\.distanceKm) == [15, 5, 10])
        #expect(standings.last?.progress == .time(today: nil, target: 2_400))
    }

    @Test func goalEqualToTheRaceGoalAppearsOnce() {
        let race = GoalStanding(
            id: UUID(), distanceKm: 10, targetSeconds: 2_400, race: GoalStandingRace(name: "10K", day: today.adding(days: 10)),
            progress: .time(today: 2_416, target: 2_400)
        )
        func goal(_ kilometers: Double, _ seconds: Double) -> GoalSnapshot {
            GoalSnapshot(
                id: UUID(), kind: .time, distanceKm: kilometers, targetSeconds: seconds, deadline: nil, paceSecondsPerKm: nil,
                progress: .time(TimeGoalProgress(todaySeconds: 2_416, gapSeconds: 16, achievedOn: nil))
            )
        }
        let later = GoalStanding(
            id: UUID(), distanceKm: 10, targetSeconds: 2_400, race: GoalStandingRace(name: "Outra 10K", day: today.adding(days: 60)),
            progress: .time(today: 2_416, target: 2_400)
        )
        #expect(goalStandings(races: [race, later], goals: [goal(10, 2_400), goal(10, 2_340)]).map(\.targetSeconds) == [2_400, 2_340])
    }

    @Test func achievedAndLongGoalsKeepTheirProgress() {
        let long = GoalSnapshot(
            id: UUID(), kind: .continuousLong, distanceKm: 16, targetSeconds: nil, deadline: nil, paceSecondsPerKm: 290,
            progress: .continuousLong(LongGoalProgress(runs: [LongRunCheck(activityId: 1, day: today, distanceKm: 16)], metCount: 0, bestContinuousKm: nil, achievedOn: nil))
        )
        let done = GoalSnapshot(
            id: UUID(), kind: .time, distanceKm: 5, targetSeconds: 1_200, deadline: nil, paceSecondsPerKm: nil,
            progress: .time(TimeGoalProgress(todaySeconds: 1_190, gapSeconds: -10, achievedOn: today))
        )
        #expect(goalStandings(races: [], goals: [long, done]).map(\.progress) == [.longRuns(met: 0, total: 1), .achieved(today)])
    }
}
