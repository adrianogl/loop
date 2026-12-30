import FITReader
import Foundation
import LoopCore
import Storage
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerMediumLongTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let monday = Day(year: 2027, month: 1, day: 4)
    private let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)

    private func plan() -> TrainerPlan {
        let cycle = TrainerCycleSettings(focus: .performance, referenceMeters: 42_195, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000)
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: cycle), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: TrainerHistory(runs: []), today: monday, now: now, startMeters: 70_000, peakMeters: 85_000, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 296, .threshold: 253]
        )
    }

    private func classified(_ workout: TrainerWorkout) -> RunKind {
        let steps = [PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: workout.totalMeters), target: .speed(low: 3.2, high: 3.5))]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: workout.title, steps: steps), laps: [])
        let record = ActivityRecord(
            activityId: 1, typeKey: "running", name: "Corrida", start: .now, distance: workout.totalMeters + 10, duration: workout.totalMeters * 0.3,
            workoutName: workout.title, structureData: try? JSONEncoder().encode(structure)
        )
        return classifyRun(record, longGoalKm: nil)
    }

    private func firstWeek(_ plan: TrainerPlan) throws -> (workouts: [TrainerWorkout], medium: TrainerWorkout, long: TrainerWorkout) {
        let workouts = plan.workouts.filter { $0.day >= monday && $0.day < monday.adding(days: 7) }.sorted { $0.day < $1.day }
        return (workouts, try #require(workouts.first { $0.variant == .mediumLong }), try #require(workouts.first { $0.kind == .long }))
    }

    private func runs(_ workouts: [TrainerWorkout], through day: Day) -> [TrainerRun] {
        workouts.filter { $0.totalMeters > 0 && $0.kind != .long && $0.day <= day }.enumerated().map { index, workout in
            TrainerRun(
                activityId: Int64(index + 1), day: workout.day, meters: workout.totalMeters + 10, seconds: workout.totalMeters * 0.3,
                kind: workout.variant == .mediumLong ? classified(workout) : runKind(workout.kind), pauses: 0
            )
        }
    }

    @Test func mediumLongIsNotOfferedAsTheLongRun() throws {
        let plan = plan()
        let week = try firstWeek(plan)
        #expect(week.medium.totalMeters >= 14_000)
        #expect(week.medium.totalMeters >= week.long.totalMeters * TrainerEngineConstants.doneSwapShare)
        let history = TrainerHistory(runs: runs(week.workouts, through: week.medium.day))
        let draft = try #require(TrainerEngine.reorderDraft(
            plan, strength: nil, today: week.medium.day, doneDays: Set(history.runs.map(\.day)), strengthDoneDays: []
        ))

        #expect(TrainerEngine.detectedDoneSwap(plan, draft: draft, history: history, today: week.medium.day) == nil)
        #expect(TrainerEngine.status(of: week.medium, history: history, today: week.medium.day, plan: plan).status == .done)
    }

    @Test func mediumLongDoesNotTakeTheLongRunOfTheWeek() throws {
        let plan = plan()
        let week = try firstWeek(plan)
        var history = TrainerHistory(runs: runs(week.workouts, through: week.long.day))

        let morning = TrainerEngine.status(of: week.long, history: history, today: week.long.day, plan: plan)
        #expect(morning.status == .today)
        #expect(morning.run == nil)

        let sunday = week.long.day.adding(days: 1)
        history.runs.append(TrainerRun(activityId: 99, day: sunday, meters: week.long.totalMeters + 20, seconds: week.long.totalMeters * 0.296, kind: .long, pauses: 0))
        let done = TrainerEngine.status(of: week.long, history: history, today: sunday.adding(days: 1), plan: plan)
        #expect(done.status == .done)
        #expect(done.run?.day == sunday)
        #expect(TrainerEngine.status(of: week.medium, history: history, today: sunday.adding(days: 1), plan: plan).run?.day == week.medium.day)

        let closed = TrainerEngine.adjust(plan, history: history, today: sunday.adding(days: 1), now: now, trigger: .weekEnded(1))
        #expect(closed.weeks.first { $0.index == 2 }?.longMeters == plan.weeks.first { $0.index == 2 }?.longMeters)
        #expect(closed.cappedLongs.isEmpty)
        #expect(closed.heldLongs.isEmpty)
    }

    @Test func missedLongRunIsNotHiddenByTheMediumLong() throws {
        let plan = plan()
        let week = try firstWeek(plan)
        let history = TrainerHistory(runs: runs(week.workouts, through: week.long.day))
        let planWeek = try #require(plan.weeks.first { $0.index == 1 })

        #expect(TrainerEngine.skippedLong(week.long, week: planWeek, plan: plan, history: history, today: monday.adding(days: 8)))
    }

    @Test func longRunInBlocksDoneOnAnotherDayStillCounts() throws {
        let target = TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 12 * 7 + 6), distanceMeters: 21_097.5, goalSeconds: 5_400)
        let plan = TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []), today: monday, now: now,
            startMeters: 60_000, peakMeters: 75_000, paceOverrides: [.easy: 300, .long: 296, .threshold: 253]
        )
        let long = try #require(plan.workouts.first { $0.kind == .long && $0.steps.contains { $0.kind == .work && $0.repeats >= 3 } })
        let steps = [
            PrescribedStep(index: 0, intensity: .warmup, duration: .distance(meters: 3_000), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 3_000), target: .speed(low: 3.8, high: 3.95)),
            PrescribedStep(index: 2, intensity: .recovery, duration: .distance(meters: 1_000), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 2), target: .open),
            PrescribedStep(index: 4, intensity: .active, duration: .distance(meters: 3_000), target: .speed(low: 3.8, high: 3.95)),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: long.title, steps: steps), laps: [])
        let record = ActivityRecord(
            activityId: 1, typeKey: "running", name: "Corrida", start: .now, distance: long.totalMeters, duration: long.totalMeters * 0.29,
            workoutName: long.title, structureData: try JSONEncoder().encode(structure)
        )
        let kind = classifyRun(record, longGoalKm: nil)
        let sunday = long.day.adding(days: 1)
        let history = TrainerHistory(runs: [TrainerRun(activityId: 1, day: sunday, meters: long.totalMeters, seconds: long.totalMeters * 0.29, kind: kind, pauses: 0)])

        #expect(kind == .long)
        #expect(TrainerEngine.status(of: long, history: history, today: sunday.adding(days: 1), plan: plan).run?.day == sunday)
    }
}
