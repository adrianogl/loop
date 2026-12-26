import Foundation
import GarminAPI
import Insights
import LoopCore
@testable import loop

enum PlannedRunFixtures {
    static let day = Day(iso: "2026-12-29")!
    static let today = Day(iso: "2026-12-26")!
    static let paces = TrainerPaces(easy: 300, long: 300, threshold: 253, vo2max: 235, marathon: 270)
    static let zones = PlanZones(paces: paces, bands: TrainerZones.bands(thresholdHeartRate: 170, paces: paces))
    static let easyBand = PaceBand(fastest: 292, slowest: 306)
    private static let easyPace = PlannedTarget.pace(fastest: 292, slowest: 306)

    static let threshold = series("Limiar 6 x 1 km", count: 6, meters: 1_000, target: .pace(fastest: 250, slowest: 256), rest: 120, easy: easyPace)
    static let withoutPace = series("Intervalado", count: 8, meters: 400, target: nil, rest: 90, easy: nil)
    static let easy = plan("Rodagem 10 km", meters: 10_000, seconds: 2_990, steps: [PlannedStep(kind: .active, meters: 10_000, target: easyPace)])
    static let race = plan("Prova 21 km", meters: 21_000, seconds: 5_600, steps: [
        PlannedStep(kind: .active, meters: 21_000, target: .pace(fastest: 262, slowest: 270)),
    ])
    static let strides = plan("Rodagem 10 km", meters: 10_000, seconds: 3_000, steps: [
        PlannedStep(kind: .active, meters: 9_400, target: easyPace),
        PlannedStep(kind: .other, repeats: 6, children: [
            PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 220, slowest: 226)), PlannedStep(kind: .rest, seconds: 60),
        ]),
    ])

    static func series(_ title: String, count: Int, meters: Double, target: PlannedTarget?, rest: Double, easy: PlannedTarget?) -> PlannedWorkout {
        let total = 4_000 + Double(count) * meters
        return plan(title, meters: total, seconds: total * 0.32, steps: [
            PlannedStep(kind: .warmup, meters: 2_000, target: easy),
            PlannedStep(kind: .other, repeats: count, children: [PlannedStep(kind: .active, meters: meters, target: target), PlannedStep(kind: .rest, seconds: rest)]),
            PlannedStep(kind: .cooldown, meters: 2_000, target: easy),
        ])
    }

    static func plan(_ title: String, meters: Double?, seconds: Double?, steps: [PlannedStep]) -> PlannedWorkout {
        PlannedWorkout(id: 1, day: day.iso, title: title, estimatedSeconds: seconds, estimatedMeters: meters, steps: steps)
    }

    static let goal = GoalSnapshot(
        id: UUID(), kind: .time, distanceKm: 10, targetSeconds: 2_400, deadline: nil, paceSecondsPerKm: nil,
        progress: .time(TimeGoalProgress(todaySeconds: nil, gapSeconds: nil, achievedOn: nil))
    )

    static func page(_ plan: PlannedWorkout, today: Day = today, trainer: PlannedTrainerDay? = nil) -> PlannedRunPageData {
        PlannedRunPageBuilder.page(PlannedRunPageInput(plan: plan, today: today, zones: zones, easyBand: easyBand, trainer: trainer))
    }

    static func briefing(_ plan: PlannedWorkout, completed: CompletedCheck? = nil, today: Day = day) -> PlannedBriefing {
        let kilometers = (plan.estimatedMeters ?? 0) / 1_000
        let similar = [(12, 0.0, 302.0), (5, 0.4, 305), (1, 1.1, 309)].map { item in
            SimilarRun(
                day: Day(iso: "2026-12-\(item.0 < 10 ? "0" : "")\(item.0)")!, kilometers: kilometers - item.1, paceSecondsPerKm: item.2,
                averageHeartRate: 150, maxHeartRate: 170, aerobicEffect: 3, load: 150, fadeSecondsPerKm: 2
            )
        }
        var input = BriefingInput(
            plan: plan, today: today, similar: similar, readiness: 74, weekDoneKm: 30, weekPlannedKm: 50, weekGoalKm: 50, daysSinceHard: 1,
            race: PlannedRaceContext(name: "Prova", days: 40, longestKilometers: 16, longTargetKilometers: 20), course: nil, completed: completed, goals: [goal]
        )
        input.zones = zones
        return PlannedBriefingBuilder.briefing(input)
    }
}
