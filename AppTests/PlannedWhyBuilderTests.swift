import GarminAPI
import Insights
import Testing
import LoopCore
@testable import loop

struct PlannedWhyBuilderTests {
    private let iso = "2026-12-08"
    private let garminId: Int64 = 9_001

    private func plan(id: Int64? = nil, day: String? = nil) -> PlannedWorkout {
        PlannedWorkout(id: id ?? garminId, day: day ?? iso, title: "Limiar 10 km", estimatedSeconds: nil, estimatedMeters: 10_000, steps: [])
    }

    private func records(workoutId: Int64? = nil, kind: TrainerSendKind = .run) -> [String: TrainerSentRecord] {
        let record = TrainerSentRecord(workoutId: workoutId ?? garminId, signature: "abc", day: iso, kind: kind, title: "Limiar 10 km")
        return [TrainerSendConstants.runKeyPrefix + iso: record]
    }

    private func workout() -> TrainerWorkout {
        TrainerWorkout(day: Day(iso: iso) ?? Day.today(), kind: .threshold, title: "Limiar 10 km", totalMeters: 10_000, steps: [], rationale: "")
    }

    @Test func garminWorkoutSentByTheTrainerMatchesThePlan() {
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(), records: records(), workout: workout()) == workout())
    }

    @Test func manualGarminWorkoutOnTheSameDayDoesNotMatch() {
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(id: 1_234), records: records(), workout: workout()) == nil)
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(), records: [:], workout: workout()) == nil)
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(), records: records(kind: .strength), workout: workout()) == nil)
    }

    @Test func workoutFromAnotherDayDoesNotMatch() {
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(day: "2026-12-09"), records: records(), workout: workout()) == nil)
        #expect(PlannedWhyBuilder.trainerWorkout(plan: plan(), records: records(), workout: nil) == nil)
    }
}
