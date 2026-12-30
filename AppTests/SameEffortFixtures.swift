import FITReader
import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
@testable import loop

@MainActor
enum SameEffortFixtures {
    static func report(today: Day) -> SameEffortReport {
        guard let container = try? store(today: today) else { return .empty }
        return (try? sameEffortReport(context: container.mainContext, today: today, period: .sixMonths)) ?? .empty
    }

    static func store(today: Day) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        for index in 0..<38 {
            let noise = [7.0, -6, 3, -9, 8, -2, 4, -5][index % 8]
            let pace = index < 14 ? 312 + noise : 296 + noise
            container.mainContext.insert(try workout(id: Int64(index), day: today.adding(days: -170 + index * 4), name: "Rodagem", pace: pace, heartRate: 149))
        }
        for index in 0..<19 {
            let pace = 249 + [6.0, -7, 4, -8, 9, -4][index % 6]
            container.mainContext.insert(try workout(id: Int64(100 + index), day: today.adding(days: -160 + index * 8), name: "Limiar", pace: pace, heartRate: 164))
        }
        for (index, end) in [150, 156, 149, 157, 145, 156, 153, 150].enumerated() {
            container.mainContext.insert(try longRun(id: Int64(200 + index), day: today.adding(days: -165 + index * 22), endHeartRate: end))
        }
        try container.mainContext.save()
        return container
    }

    private static func workout(id: Int64, day: Day, name: String, pace: Double, heartRate: Int) throws -> ActivityRecord {
        let step = PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 8_000), target: .open)
        let lap = LapSummary(
            stepIndex: 0, intensity: .active, startOffset: 0, timerSeconds: pace * 8, distance: 8_000, avgSpeed: 1_000 / pace, avgHeartRate: heartRate
        )
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: [step]), laps: [lap])
        return ActivityRecord(
            activityId: id, typeKey: "running", start: day.chartDate, distance: 8_000, duration: pace * 8, localDay: day.iso, workoutName: name,
            structureData: try JSONEncoder().encode(structure)
        )
    }

    private static func longRun(id: Int64, day: Day, endHeartRate: Int) throws -> ActivityRecord {
        let samples = stride(from: 0.0, to: 16_000, by: 17.5).map { meters in
            FITSample(t: meters / 3.5, heartRate: meters < 9_000 ? 150 : endHeartRate, speed: 3.5, distance: meters)
        }
        return ActivityRecord(
            activityId: id, typeKey: "running", start: day.chartDate, distance: 16_000, duration: 16_000 / 3.5,
            samplesData: try JSONEncoder().encode(samples), localDay: day.iso, workoutName: "Longão"
        )
    }
}
