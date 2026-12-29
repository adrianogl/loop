import FITReader
import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
@testable import loop

enum DetailedNarrativeFixtures {
    static let garminId: Int64 = 20_000_000_001
    static let now = Date(timeIntervalSince1970: 1_773_144_000)

    private typealias S = SyntheticRun

    static func repeats(_ paces: [Double] = [226, 231, 234, 239, 236, 233, 232, 228], short: [Double] = [217, 224, 222], heartRate: Double = 160, heartRateStep: Double = 1) -> SyntheticRun {
        let strides = [220.0, 222, 224, 221].flatMap { pace in
            [
                S.Segment(step: 1, intensity: .active, meters: 100, seconds: pace / 10, heartRateFrom: 130, heartRateTo: 140),
                S.Segment(step: 2, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: 140, heartRateTo: 130),
            ]
        }
        let long = paces.enumerated().flatMap { index, pace in
            [
                S.Segment(step: 4, intensity: .active, meters: 400, seconds: pace * 0.4, heartRateFrom: heartRate + Double(index) * heartRateStep, heartRateTo: heartRate + Double(index) * heartRateStep),
                S.Segment(step: 5, intensity: .rest, meters: 10, seconds: index == 3 ? 90 : 60, heartRateFrom: 150, heartRateTo: 130),
            ]
        }
        let final = short.flatMap { pace in
            [
                S.Segment(step: 7, intensity: .active, meters: 200, seconds: pace * 0.2, heartRateFrom: heartRate, heartRateTo: heartRate),
                S.Segment(step: 8, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: 150, heartRateTo: 130),
            ]
        }
        return SyntheticRun(
            steps: [
                S.step(0, .warmup, meters: 3_000), S.step(1, .active, meters: 100, target: S.pace(220, 226)), S.rest(2, seconds: 60), S.repeats(3, from: 1, count: 4),
                S.step(4, .active, meters: 400, target: S.pace(230, 236)), S.rest(5, seconds: 60), S.repeats(6, from: 4, count: paces.count),
                S.step(7, .active, meters: 200, target: S.pace(220, 226)), S.rest(8, seconds: 60), S.repeats(9, from: 7, count: short.count),
            ],
            segments: [S.Segment(step: 0, intensity: .warmup, meters: 3_000, seconds: 900, heartRateFrom: 140, heartRateTo: 140)] + strides + long + final
        )
    }

    static let twelve = repeats([226, 231, 232, 233, 234, 234, 235, 233, 231, 230, 231, 230], short: [222, 221, 220], heartRate: 163, heartRateStep: -0.7)

    static func thresholds(pace: Double = 240) -> SyntheticRun {
        SyntheticRun(
            steps: [S.step(0, .active, meters: 2_000, target: S.pace(236, 244)), S.rest(1, seconds: 120), S.repeats(2, from: 0, count: 3)],
            segments: (0 ..< 3).flatMap { _ in
                [
                    S.Segment(step: 0, intensity: .active, meters: 2_000, seconds: pace * 2, heartRateFrom: 165, heartRateTo: 165),
                    S.Segment(step: 1, intensity: .rest, meters: 10, seconds: 120, heartRateFrom: 165, heartRateTo: 130),
                ]
            }
        )
    }

    static func steady(kilometers: Int, id: Int64, daysAgo: Int, name: String = "Rodagem") -> ActivityRecord {
        record(continuous(Array(repeating: 300, count: kilometers), heartRates: Array(repeating: 140, count: kilometers)), name: name, id: id, daysAgo: daysAgo)
    }

    static func continuous(_ paces: [Double], heartRates: [Double]) -> SyntheticRun {
        SyntheticRun(
            steps: [S.step(0, .active, meters: Double(paces.count) * 1_000)],
            segments: zip(paces, heartRates).map { S.Segment(step: 0, intensity: .active, meters: 1_000, seconds: $0, heartRateFrom: $1, heartRateTo: $1) }
        )
    }

    static let easy = continuous([310, 306, 304, 300, 302, 299, 298, 296, 294, 290], heartRates: [130, 138, 140, 142, 143, 144, 146, 147, 148, 150])
    static let long = continuous(
        [300, 296, 294, 292, 290, 291, 289, 290, 288, 290, 287, 289, 288, 286, 310, 285], heartRates: [130, 138, 140, 142, 143, 144, 145, 145, 146, 146, 147, 147, 148, 149, 152, 150]
    )

    static func record(_ run: SyntheticRun, name: String, id: Int64 = garminId, daysAgo: Int = 0, climbingKm: Int? = nil, pauseAtKm: Int? = nil) -> ActivityRecord {
        var samples = run.samples
        var structure = run.structure
        if let climbingKm {
            samples = samples.map { sample in
                var sample = sample
                let done = min(max((sample.distance ?? 0) - Double(climbingKm - 1) * 1_000, 0), 1_000)
                sample.altitude = 800 + done * 0.03
                return sample
            }
        }
        if let pauseAtKm, let index = samples.firstIndex(where: { ($0.distance ?? 0) >= Double(pauseAtKm) * 1_000 - 500 }) {
            for lap in structure.laps.indices where structure.laps[lap].startOffset >= samples[index].t { structure.laps[lap].startOffset += 90 }
            for later in samples.indices where later >= index { samples[later].t += 90 }
        }
        let start = now.addingTimeInterval(-Double(daysAgo) * 86_400 - 7_200)
        let meters = run.segments.reduce(0) { $0 + $1.meters }
        let seconds = run.segments.reduce(0) { $0 + $1.seconds }
        let record = ActivityRecord(
            activityId: id, typeKey: "running", name: "Praça Inventada", start: start, locationName: "Cidade Inventada", distance: meters, duration: seconds, movingDuration: seconds,
            samplesData: try? JSONEncoder().encode(samples), fitProcessed: true, localDay: Day.today(now: start).iso, workoutName: name,
            structureData: try? JSONEncoder().encode(structure), scoreValue: 90
        )
        record.weatherTemperature = 25
        record.weatherCheckedAt = start
        return record
    }

    @MainActor static func container(_ records: [ActivityRecord], readiness: Int? = 60, stress: Int? = 30, goals: [GoalRecord] = []) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        records.forEach(container.mainContext.insert)
        goals.forEach(container.mainContext.insert)
        if let readiness, let day = records.first?.localDay {
            let daily = DailyRecord(day: day, sleepScore: 77, readinessScore: readiness)
            daily.stressAvg = stress
            container.mainContext.insert(daily)
        }
        try container.mainContext.save()
        return container
    }

    static let fading = continuous(Array(repeating: 271, count: 9) + [283, 291, 299], heartRates: (0 ..< 12).map { 159 + Double($0) })

    @MainActor static func fadingLong() throws -> ModelContainer {
        let specs: [(daysAgo: Int, start: Double, fade: Int?, readiness: Int)] = [
            (84, 270, nil, 82), (74, 273, 9, 55), (64, 280, nil, 75), (54, 272, 8, 70), (44, 282, 13, 65), (34, 271, 9, 50), (24, 285, nil, 85), (14, 270, nil, 90),
        ]
        let similar = specs.enumerated().map { index, spec in
            let count = spec.readiness < 60 ? 14 : 20
            let paces = (1 ... count).map { km in spec.fade.map { km >= $0 ? spec.start + 12 : spec.start } ?? spec.start }
            let run = continuous(paces, heartRates: Array(repeating: 161 - Double(index), count: count))
            return record(SyntheticRun(steps: [S.step(0, .active, meters: 20_000)], segments: run.segments), name: "Longão 20 km", id: garminId + 700 + Int64(index), daysAgo: spec.daysAgo)
        }
        let week = [(12, 2), (14, 3), (12, 5)].map { steady(kilometers: $0.0, id: garminId + 720 + Int64($0.1), daysAgo: $0.1) }
        let container = try container([record(fading, name: "Longão 20 km")] + similar + week, readiness: 58)
        for (record, spec) in zip(similar, specs) {
            guard let day = record.localDay else { continue }
            let daily = DailyRecord(day: day, readinessScore: spec.readiness)
            daily.stressAvg = 30
            container.mainContext.insert(daily)
        }
        try container.mainContext.save()
        return container
    }

    @MainActor static func source(_ records: [ActivityRecord], watch: WatchKind? = .garmin, stress: Int? = 30, plannedMeters: Double? = nil, goals: [GoalRecord] = []) throws -> DetailedNarrativeSource? {
        DetailedNarrativeSource.load(activityId: records[0].activityId, container: try container(records, stress: stress, goals: goals), watch: watch, plannedMeters: plannedMeters)
    }
}
