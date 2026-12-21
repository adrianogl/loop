import FITReader
import Foundation
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Insights

private func categoryRun(
    id: Int64,
    daysAgo offset: Int = 0,
    distance: Double = 8_000,
    typeKey: String = "running",
    workoutName: String? = nil,
    structure: WorkoutStructure? = nil,
    score: Int? = 40
) -> ActivityRecord {
    let day = daysAgo(offset)
    let record = ActivityRecord(
        activityId: id,
        typeKey: typeKey,
        start: noon(day),
        distance: distance,
        duration: 2_640,
        fitProcessed: true,
        localDay: day.iso,
        workoutName: workoutName,
        structureData: structure.flatMap { try? JSONEncoder().encode($0) }
    )
    record.scoreValue = score
    return record
}

private let prescribed = WorkoutStructure(prescription: WorkoutPrescription(steps: [
    PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 8_000), target: .open),
]))

@Suite struct RunCategoryTests {
    @Test func runWithoutPrescriptionOrRaceIsFree() {
        let run = categoryRun(id: 1, structure: WorkoutStructure(laps: []))

        #expect(RaceIndex().category(of: run) == .free)
        #expect(RaceIndex().isFreeRun(run))
        #expect(RaceIndex().countedScore(run) == nil)
    }

    @Test func plannedWorkoutIsPrescribed() {
        let named = categoryRun(id: 1, workoutName: "Rodagem 8 km")
        let structured = categoryRun(id: 2, structure: prescribed)

        #expect(RaceIndex().category(of: named) == .prescribed)
        #expect(RaceIndex().category(of: structured) == .prescribed)
        #expect(RaceIndex().countedScore(named) == 40)
    }

    @Test func raceWinsOverPrescriptionAndKeepsItsScore() throws {
        let race = RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000)
        let pending = categoryRun(id: 1, distance: 9_800)
        let linked = RaceRecord(name: "5 km", day: daysAgo(20).iso, distance: 5_000, resultActivityId: 2)
        let result = categoryRun(id: 2, daysAgo: 20, distance: 5_000, workoutName: "Prova 5 km")
        let index = raceIndex([race, linked], withStrategies: false)

        #expect(index.category(of: pending) == .race)
        #expect(index.category(of: result) == .race)
        #expect(index.countedScore(pending) == 40)
    }

    @Test func notARunIsNeverFree() {
        #expect(!RaceIndex().isFreeRun(categoryRun(id: 1, typeKey: "strength_training")))
    }

    @Test func indexWithoutStrategiesKeepsTheSameRaces() throws {
        let race = RaceRecord(name: "10 km", day: fixtureToday.iso, distance: 10_000, goalSeconds: 2_400, frozenTargetSeconds: 2_400)
        let context = try makeContext([race])

        let light = try raceIndex(in: context, withStrategies: false)
        let full = try raceIndex(in: context)

        #expect(light.pending.keys == full.pending.keys)
        #expect(light.pending[fixtureToday]?.first?.strategyPaces.isEmpty == true)
        #expect(full.pending[fixtureToday]?.first?.strategyPaces.isEmpty == false)
    }
}
