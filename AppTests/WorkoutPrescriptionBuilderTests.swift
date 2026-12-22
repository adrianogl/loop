import Insights
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

struct WorkoutPrescriptionBuilderTests {
    private func row(kind: TrainerDayKind, runId: Int64? = 42) -> TrainerDayRow {
        let day = Day(iso: "2026-11-24") ?? Day.today()
        let workout = TrainerWorkout(
            day: day, kind: kind, title: "Tiros", totalMeters: 10_000, steps: [],
            paceLow: 260, paceHigh: 270, rationale: ""
        )
        let run = runId.map { TrainerRun(activityId: $0, day: day, meters: 10_240, seconds: 3_000, kind: .intervals) }
        return TrainerDayRow(workout: workout, status: .done, run: run, isChanged: false)
    }

    @Test func runOfThePlannedDayFindsTheWorkout() {
        #expect(WorkoutPrescriptionBuilder.workout(row: row(kind: .threshold), activityId: 42, isRun: true)?.totalMeters == 10_000)
    }

    @Test func nothingWithoutPlanRestDayOrNonRun() {
        #expect(WorkoutPrescriptionBuilder.workout(row: nil, activityId: 42, isRun: true) == nil)
        #expect(WorkoutPrescriptionBuilder.workout(row: row(kind: .off), activityId: 42, isRun: true) == nil)
        #expect(WorkoutPrescriptionBuilder.workout(row: row(kind: .threshold), activityId: 42, isRun: false) == nil)
    }

    @Test func onlyTheRunMatchedByThePlanShowsTheWorkout() {
        #expect(WorkoutPrescriptionBuilder.workout(row: row(kind: .threshold), activityId: 7, isRun: true) == nil)
        #expect(WorkoutPrescriptionBuilder.workout(row: row(kind: .threshold, runId: nil), activityId: 42, isRun: true) == nil)
    }
}
