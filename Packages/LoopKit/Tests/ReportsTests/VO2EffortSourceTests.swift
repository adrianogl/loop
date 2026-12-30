import FITReader
import Foundation
import Metrics
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Reports

private let today = Day(iso: "2026-11-08")!

private struct Part {
    var intensity: StepIntensity
    var meters: Double
    var pace: Double
}

private func noon(_ day: Day) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))!
}

private func workout(id: Int64, daysAgo: Int, name: String, lead: [Part], reps: Int, rep: Part, rest: Part?) -> ActivityRecord {
    var steps: [PrescribedStep] = []
    var laps: [LapSummary] = []
    var offset = 0.0
    var total = 0.0
    func lap(_ index: Int, _ part: Part) {
        let seconds = part.meters / 1_000 * part.pace
        laps.append(LapSummary(
            stepIndex: index, intensity: part.intensity, startOffset: offset, timerSeconds: seconds, distance: part.meters,
            avgSpeed: 1_000 / part.pace, avgHeartRate: 150
        ))
        offset += seconds
        total += part.meters
    }
    for part in lead {
        steps.append(PrescribedStep(index: steps.count, intensity: part.intensity, duration: .distance(meters: part.meters), target: .open))
        lap(steps.count - 1, part)
    }
    let first = steps.count
    steps.append(PrescribedStep(
        index: first, intensity: rep.intensity, duration: .distance(meters: rep.meters),
        target: .speed(low: 1_000 / (rep.pace + 3), high: 1_000 / (rep.pace - 3))
    ))
    if let rest { steps.append(PrescribedStep(index: first + 1, intensity: rest.intensity, duration: .distance(meters: rest.meters), target: .open)) }
    if reps > 1 { steps.append(PrescribedStep(index: steps.count, intensity: .other, duration: .repeatSteps(fromIndex: first, count: reps), target: .open)) }
    for _ in 0..<reps {
        lap(first, rep)
        if let rest { lap(first + 1, rest) }
    }
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
    let day = today.adding(days: -daysAgo)
    return ActivityRecord(
        activityId: id, typeKey: "running", start: noon(day), distance: total, duration: offset,
        localDay: day.iso, workoutName: name, structureData: try! JSONEncoder().encode(structure)
    )
}

private let warmup = Part(intensity: .warmup, meters: 3_000, pace: 330)
private let stand = Part(intensity: .rest, meters: 10, pace: 3_000)
private let jog = Part(intensity: .recovery, meters: 500, pace: 340)

private func series(_ id: Int64, _ daysAgo: Int, _ name: String, reps: Int, meters: Double, pace: Double, rest: Part = stand, lead: [Part] = [warmup]) -> ActivityRecord {
    workout(id: id, daysAgo: daysAgo, name: name, lead: lead, reps: reps, rep: Part(intensity: .active, meters: meters, pace: pace), rest: rest)
}

private func base() -> [ActivityRecord] {
    (0..<8).flatMap { week in
        [
            series(Int64(100 + week), 3 + week * 7, "VO2 9 km", reps: 5, meters: 1_000, pace: 235),
            series(Int64(200 + week), 5 + week * 7, "Limiar 11 km", reps: 2, meters: 4_000, pace: 255),
        ]
    }
}

private func efforts(_ records: [ActivityRecord]) throws -> [Effort] {
    let container = try TrainingSchema.container(inMemory: true)
    let context = ModelContext(container)
    records.forEach(context.insert)
    try context.save()
    return try ReportBuilder(context: context, today: today).efforts(from: records)
}

@Suite struct VO2EffortSourceTests {
    @Test(arguments: [
        ("Ritmo de prova 11 km", 2, 4_000.0, 268.0),
        ("Ritmo de prova 15 km", 3, 4_000.0, 268.0),
        ("Pace-alvo 11 km", 4, 2_000.0, 250.0),
        ("Subidas 7 km", 16, 200.0, 215.0),
        ("Tiros curtos 8 km", 10, 400.0, 215.0),
        ("Fartlek 9 km", 6, 500.0, 245.0),
    ])
    func onlyVO2WorkoutsFeedTheIntervalEffort(name: String, reps: Int, meters: Double, pace: Double) throws {
        let clean = try efforts(base())
        let rest = name.hasPrefix("Fartlek") || name.hasPrefix("Subidas") ? jog : stand
        let extra = (0..<4).map { series(Int64(300 + $0), 2 + $0 * 14, name, reps: reps, meters: meters, pace: pace, rest: rest) }

        let mixed = try efforts(base() + extra)

        #expect(mixed.filter { $0.kind == .interval } == clean.filter { $0.kind == .interval })
        for distance in [1_000.0, 3_000, 5_000] {
            #expect(predict(distance: distance, efforts: mixed, on: today) == predict(distance: distance, efforts: clean, on: today))
        }
    }

    @Test func longRunWithRacePaceBlocksStaysOutOfTheForecast() throws {
        let clean = try efforts(base())
        let longs = (0..<4).map { index in
            workout(
                id: Int64(400 + index), daysAgo: 1 + index * 14, name: "Longão 20 km", lead: [Part(intensity: .active, meters: 9_000, pace: 330)], reps: 3,
                rep: Part(intensity: .active, meters: 3_000, pace: 270), rest: Part(intensity: .recovery, meters: 1_000, pace: 340)
            )
        }

        let mixed = try efforts(base() + longs)

        #expect(mixed.filter { $0.kind == .interval || $0.kind == .threshold } == clean.filter { $0.kind == .interval || $0.kind == .threshold })
        for distance in [1_000.0, 3_000, 5_000, 10_000] {
            #expect(predict(distance: distance, efforts: mixed, on: today) == predict(distance: distance, efforts: clean, on: today))
        }
    }

    @Test(arguments: ["Ritmo específico 13 km", "Ritmo de prova 13 km", "Pace-alvo 13 km"])
    func goalPaceInASingleBlockStaysOutOfTheThresholdEffort(name: String) throws {
        let clean = try efforts(base())
        let extra = (0..<4).map { series(Int64(500 + $0), 2 + $0 * 14, name, reps: 1, meters: 10_000, pace: 268) }

        let mixed = try efforts(base() + extra)

        #expect(mixed.filter { $0.kind == .interval || $0.kind == .threshold } == clean.filter { $0.kind == .interval || $0.kind == .threshold })
        for distance in [5_000.0, 10_000, 21_097.5] {
            #expect(predict(distance: distance, efforts: mixed, on: today) == predict(distance: distance, efforts: clean, on: today))
        }
    }

    @Test func vo2WorkoutsStillFeedTheIntervalEffort() throws {
        let all = try efforts(base())

        let interval = try #require(all.last { $0.kind == .interval })
        #expect(abs(interval.seconds - (235 + 4) * 5) < 1)
    }
}
