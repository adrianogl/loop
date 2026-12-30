import Foundation
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct RaceKindTests {
    private let raceDay = Day(year: 2026, month: 11, day: 15)

    private func run(_ id: Int64, on day: Day, meters: Double, workoutName: String? = nil) -> ActivityRecord {
        ActivityRecord(
            activityId: id, typeKey: "running", name: "Corrida", start: .now, distance: meters, duration: meters * 0.3,
            localDay: day.iso, workoutName: workoutName
        )
    }

    @Test func runAtTheRaceDistanceOnAnotherDayIsNotARace() {
        let races = RaceIndex(pending: [raceDay: [RaceTarget(distance: 10_000)]])

        #expect(races.kind(of: run(1, on: raceDay.adding(days: -10), meters: 10_050, workoutName: "Opcional 10 km")) == .easy)
        #expect(races.kind(of: run(2, on: raceDay.adding(days: -3), meters: 10_050)) == .easy)
        #expect(races.kind(of: run(3, on: raceDay.adding(days: -5), meters: 10_000, workoutName: "Ritmo de prova 10 km")) == .intervals)
    }

    @Test func runOnTheRaceDayOrLinkedToARaceIsARace() {
        let races = RaceIndex(results: [7: RaceTarget(distance: 21_097.5)], pending: [raceDay: [RaceTarget(distance: 10_000)]])

        #expect(races.kind(of: run(1, on: raceDay, meters: 10_120)) == .race)
        #expect(races.kind(of: run(7, on: raceDay.adding(days: -30), meters: 21_300, workoutName: "Rodagem")) == .race)
        #expect(races.kind(of: run(2, on: raceDay, meters: 4_000)) == .easy)
        #expect(RaceIndex().kind(of: run(3, on: raceDay, meters: 10_050, workoutName: "Prova 10 km")) == .race)
    }

    @Test func detailedAnalysisTreatsOnlyTheRealRaceAsRace() throws {
        let races = RaceIndex(pending: [fixtureToday: [RaceTarget(distance: 10_000)]])
        let easy = makeRun(id: 1, offset: 7, name: "Corrida", kilometers: 10, paces: Array(repeating: 330, count: 10))
        let race = makeRun(id: 2, offset: 0, name: "Corrida", kilometers: 10, paces: Array(repeating: 270, count: 10))

        #expect(try #require(detailedAnalysis(record: easy, history: [], daily: [], races: races)).kind == .easy)
        #expect(try #require(detailedAnalysis(record: race, history: [easy], daily: [], races: races)).kind == .race)
    }
}
