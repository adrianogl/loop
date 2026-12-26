import FITReader
import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import WorkoutAnalysis
@testable import loop

enum PlanDoneFixtures {
    private typealias S = SyntheticRun
    typealias F = DetailedNarrativeFixtures

    static let easyBand = PaceBand(fastest: 290, slowest: 305)
    static let runDay = Day.today(now: F.now.addingTimeInterval(-7_200))
    static let today = runDay.adding(days: 40)

    static let threshold = TrainerWorkout(
        day: runDay, kind: .threshold, title: "Limiar 10 km", totalMeters: 10_000,
        steps: [
            TrainerStep(kind: .warmup, meters: 2_000, paceLow: 290, paceHigh: 305), TrainerStep(kind: .work, repeats: 6, meters: 1_000, restSeconds: 60, paceLow: 250, paceHigh: 256),
            TrainerStep(kind: .cooldown, meters: 2_000, paceLow: 290, paceHigh: 305),
        ], rationale: ""
    )
    static let easy = steady(.easy, "Rodagem 10 km", meters: 10_000, low: 290, high: 305)
    static let long = steady(.long, "Longão 16 km", meters: 16_000, low: 288, high: 296)

    static func steady(_ kind: TrainerDayKind, _ title: String, meters: Double, low: Double, high: Double) -> TrainerWorkout {
        TrainerWorkout(
            day: runDay, kind: kind, title: title, totalMeters: meters, steps: [TrainerStep(kind: .steady, meters: meters, paceLow: low, paceHigh: high)],
            paceLow: low, paceHigh: high, rationale: ""
        )
    }

    static func thresholdRun(_ paces: [Double] = [255, 254, 254, 253, 252, 251], heartRate: Double = 167) -> SyntheticRun {
        SyntheticRun(
            steps: [
                S.step(0, .warmup, meters: 2_000), S.step(1, .active, meters: 1_000, target: S.pace(250, 256)), S.rest(2, seconds: 60), S.repeats(3, from: 1, count: paces.count),
                S.step(4, .cooldown, meters: 2_000),
            ],
            segments: [S.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 600, heartRateFrom: 135, heartRateTo: 135)]
                + paces.flatMap { pace in
                    [
                        S.Segment(step: 1, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: heartRate, heartRateTo: heartRate),
                        S.Segment(step: 2, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: heartRate, heartRateTo: 130),
                    ]
                }
                + [S.Segment(step: 4, intensity: .cooldown, meters: 2_000, seconds: 600, heartRateFrom: 140, heartRateTo: 140)]
        )
    }

    static func record(_ run: SyntheticRun, name: String, id: Int64 = F.garminId, daysAgo: Int = 0, heartRate: Double? = 150, effect: Double? = 3.8, load: Double? = 156) -> ActivityRecord {
        let record = F.record(run, name: name, id: id, daysAgo: daysAgo)
        record.averageHR = heartRate
        record.aerobicTrainingEffect = effect
        record.anaerobicTrainingEffect = effect == nil ? nil : 1.2
        record.activityTrainingLoad = load
        record.zoneSeconds = [120, 1_200, 600, 1_100, 350]
        return record
    }

    static func similar(_ name: String, _ runs: [(run: SyntheticRun, effect: Double, load: Double)], heartRate: Double = 150) -> [ActivityRecord] {
        runs.enumerated().map { index, item in
            record(item.run, name: name, id: F.garminId + Int64(index) + 1, daysAgo: (index + 1) * 7, heartRate: heartRate + Double(index) * 4, effect: item.effect, load: item.load)
        }
    }

    static let similarThresholds = [(thresholdRun(heartRate: 162), 3.6, 140.0), (thresholdRun(heartRate: 170), 3.9, 156.0)]

    static func goal() -> GoalRecord {
        GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
    }

    @MainActor static func table(_ records: [ActivityRecord], plan: PlanDonePlan, goals: [GoalRecord] = []) throws -> PlanDoneTable? {
        let container = try F.container(records, goals: goals)
        let model = WorkoutDetailModel(activityId: records[0].activityId, context: container.mainContext)
        return PlanDoneLoader.table(model, plan: plan, easyBand: easyBand, context: container.mainContext, today: today)
    }
}
