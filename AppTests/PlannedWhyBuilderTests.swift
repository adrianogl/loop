import GarminAPI
import Insights
import Testing
import TrainingCore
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

    private func workout(rationale: String = "Sobe o limiar sem pesar a semana.", method: TrainerMethod? = nil) -> TrainerWorkout {
        TrainerWorkout(
            day: Day(iso: iso) ?? Day.today(), kind: .threshold, title: "Limiar 10 km", totalMeters: 10_000, steps: [],
            rationale: rationale, method: method
        )
    }

    @Test func garminWorkoutSentByTheTrainerShowsTheRationale() throws {
        let why = try #require(PlannedWhyBuilder.why(plan: plan(), records: records(), workout: workout()))
        #expect(why.rationale == "Sobe o limiar sem pesar a semana.")
        #expect(why.methodLine == nil)
    }

    @Test func methodLineAppearsOnlyWithMethod() throws {
        let why = try #require(PlannedWhyBuilder.why(plan: plan(), records: records(), workout: workout(method: .cruiseIntervals)))
        #expect(why.methodLine == TrainerText.methodLine(.cruiseIntervals))
    }

    @Test func manualGarminWorkoutOnTheSameDayDoesNotMatch() {
        #expect(PlannedWhyBuilder.why(plan: plan(id: 1_234), records: records(), workout: workout()) == nil)
        #expect(PlannedWhyBuilder.why(plan: plan(), records: [:], workout: workout()) == nil)
        #expect(PlannedWhyBuilder.why(plan: plan(), records: records(kind: .strength), workout: workout()) == nil)
    }

    @Test func workoutFromAnotherDayDoesNotMatch() {
        #expect(PlannedWhyBuilder.why(plan: plan(day: "2026-12-09"), records: records(), workout: workout()) == nil)
        #expect(PlannedWhyBuilder.why(plan: plan(), records: records(), workout: nil) == nil)
    }

    @Test func emptyRationaleHidesTheCard() {
        #expect(PlannedWhyBuilder.why(plan: plan(), records: records(), workout: workout(rationale: "  \n")) == nil)
    }
}
