import FITReader
import Foundation
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerGoalPaceRunTests {
    private let today = Day(year: 2027, month: 1, day: 4)

    private func kind(_ name: String, meters: Double) -> RunKind {
        let steps = [PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: meters), target: .speed(low: 3.6, high: 3.8))]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: [])
        let record = ActivityRecord(
            activityId: 1, typeKey: "running", name: "Corrida", start: .now, distance: meters + 3_000, duration: (meters + 3_000) * 0.29,
            workoutName: name, structureData: try? JSONEncoder().encode(structure)
        )
        return classifyRun(record, longGoalKm: nil)
    }

    private func run(_ id: Int64, daysAgo: Int, kind: RunKind, workPace: Double) -> TrainerRun {
        TrainerRun(activityId: id, day: today.adding(days: -daysAgo), meters: 13_000, seconds: 13 * 290, kind: kind, workPaceSeconds: workPace)
    }

    @Test(arguments: ["Ritmo específico 13 km", "Ritmo de prova 13 km", "Pace-alvo 13 km"])
    func goalPaceRunsDoNotMoveTheThresholdPace(name: String) {
        let threshold = (0..<3).map { run(Int64($0 + 1), daysAgo: 20 + $0 * 7, kind: .tempo, workPace: 255) }
        let goal = (0..<3).map { run(Int64($0 + 10), daysAgo: 2 + $0 * 7, kind: kind(name, meters: 10_000), workPace: 270) }

        let clean = TrainerEngine.paces(history: TrainerHistory(runs: threshold), today: today)
        let mixed = TrainerEngine.paces(history: TrainerHistory(runs: threshold + goal), today: today)

        #expect(mixed.threshold == clean.threshold)
        #expect(mixed.thresholdRuns == clean.thresholdRuns)
        #expect(mixed.thresholdWorkRuns == clean.thresholdWorkRuns)
    }
}
