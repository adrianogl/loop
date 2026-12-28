import Foundation
import Insights
import GarminAPI
import Storage
import SwiftData
import Testing
import LoopCore
import RemoteSync
import WorkoutAnalysis
@testable import loop

@Suite struct WatchFaceBuilderTests {
    private static let today = Day(iso: "2026-11-13")!

    private static func plan(_ day: Day, meters: Double?, steps: [PlannedStep] = []) -> PlannedWorkout {
        PlannedWorkout(id: Int64(day.iso.hashValue), day: day.iso, title: "Treino", estimatedSeconds: nil, estimatedMeters: meters, steps: steps)
    }

    @Test func weekPlannedKmSumsOnlyThisWeek() {
        let week = Self.today.weekStart
        let planned = [
            Self.plan(week, meters: 10_000),
            Self.plan(week.adding(days: 6), meters: 21_150),
            Self.plan(week.adding(days: 7), meters: 8_000),
            Self.plan(week.adding(days: 2), meters: nil),
        ]

        #expect(WatchFaceBuilder.weekPlannedKm(planned, today: Self.today) == 31.2)
        #expect(WatchFaceBuilder.weekPlannedKm([], today: Self.today) == nil)
    }

    @Test func weekPlannedKmPrefersThePlanThenTheCacheOverWhatIsLeftOnGarmin() throws {
        let week = Self.today.weekStart
        let leftOnGarmin = [Self.plan(week.adding(days: 6), meters: 20_000)]

        #expect(WatchFaceBuilder.weekPlannedKm(leftOnGarmin, today: Self.today, cache: [week.iso: 60], plan: [week: 75.46]) == 75.5)
        #expect(WatchFaceBuilder.weekPlannedKm(leftOnGarmin, today: Self.today, cache: [week.iso: 60]) == 60)
        #expect(WatchFaceBuilder.weekPlannedKm(leftOnGarmin, today: Self.today) == 20)
        #expect(WatchFaceBuilder.weekPlannedKm([], today: Self.today, plan: [week.adding(days: 7): 40]) == nil)
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        let face = WatchFaceBuilder.face(context: context, summary: .empty, today: Self.today, planned: leftOnGarmin, weeklyGoalKm: 0, plan: [week: 75])
        #expect(face?.weekPlannedKm == 75)
    }

    @Test func weekDoneKmCountsRunsSinceTheChosenFirstDay() throws {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        let saturday = Day(iso: "2026-11-21")!
        for (id, day, meters) in [(1, "2026-11-15", 10_000.0), (2, "2026-11-16", 6_400.0), (3, "2026-11-21", 21_000.0), (4, "2026-11-22", 5_000.0)] {
            let run = ActivityRecord(activityId: Int64(id), typeKey: "running", name: "Corrida", start: .now, distance: meters, duration: 3_000, movingDuration: 3_000)
            run.localDay = day
            context.insert(run)
        }
        let ride = ActivityRecord(activityId: 9, typeKey: "cycling", name: "Pedal", start: .now, distance: 30_000, duration: 3_000, movingDuration: 3_000)
        ride.localDay = "2026-11-18"
        context.insert(ride)
        try context.save()

        let monday = WeekStart.$scoped.withValue(.monday) { WatchFaceBuilder.weekDoneKm(context: context, today: saturday) }
        let sunday = WeekStart.$scoped.withValue(.sunday) { WatchFaceBuilder.weekDoneKm(context: context, today: saturday) }

        #expect(monday == 27.4)
        #expect(sunday == 37.4)
    }

    @Test func faceWithOnlyTheDoneKmIsNotSent() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))

        #expect(WatchFaceBuilder.face(context: context, summary: .empty, today: Self.today, planned: [], weeklyGoalKm: 0) == nil)
        #expect(WatchFaceBuilder.face(context: context, summary: .empty, today: Self.today, planned: [], weeklyGoalKm: 40)?.weekDoneKm == 0)
        let aligned = WatchFaceBuilder.face(context: context, summary: .empty, today: Self.today, planned: [], weeklyGoalKm: 40, sendsDoneKm: false)
        #expect(aligned?.weekDoneKm == nil)
        #expect(aligned?.weekGoalKm == 40)
    }

    @Test func shapeNormalizesWeightsAndKeepsZones() {
        let steps = [
            PlannedStep(kind: .warmup, seconds: 600),
            PlannedStep(kind: .active, seconds: 300, target: .zone(5)),
            PlannedStep(kind: .cooldown, seconds: 300),
        ]

        let shape = WatchFaceBuilder.shape(steps)

        #expect(shape?.map { $0[0] } == [50, 25, 25])
        #expect(shape?[1][1] == 5)
    }

    @Test func longShapeMergesPairsUpToLimit() {
        let repeats = PlannedStep(kind: .other, repeats: 20, children: [
            PlannedStep(kind: .active, seconds: 60, target: .zone(5)),
            PlannedStep(kind: .recovery, seconds: 60, target: .zone(1)),
        ])

        let shape = WatchFaceBuilder.shape([repeats])

        #expect((shape?.count ?? 0) <= WatchFaceConstants.shapeMaxSteps)
        #expect(shape?.allSatisfy { $0[1] == 5 } == true)
    }

    @Test func trainingStatusKeepsOnlyKnownKeys() {
        #expect(WatchFaceBuilder.trainingStatusKey("MAINTAINING_2") == "MAINTAINING")
        #expect(WatchFaceBuilder.trainingStatusKey("PRODUCTIVE_10") == "PRODUCTIVE")
        #expect(WatchFaceBuilder.trainingStatusKey("NO_STATUS_1") == nil)
        #expect(WatchFaceBuilder.trainingStatusKey(nil) == nil)
    }

    @Test func nextWeekShowsPhaseOrLightWeekWithKilometers() {
        let start = Self.today.weekStart
        var plan = TrainerStoreTests.plan()
        plan.weeks = [
            TrainerWeek(index: 1, start: start, phase: .base, isRecovery: false, plannedMeters: 52_000, longMeters: 16_000, thresholdFocus: "", vo2Focus: ""),
            TrainerWeek(index: 2, start: start.adding(days: 7), phase: .build, isRecovery: false, plannedMeters: 58_400, longMeters: 18_000, thresholdFocus: "", vo2Focus: ""),
        ]
        var light = plan
        light.weeks[1].isRecovery = true

        #expect(WatchFaceBuilder.nextWeekText(plan: plan, today: Self.today, released: start.adding(days: 7)) == "Construção · 58 km")
        #expect(WatchFaceBuilder.nextWeekText(plan: light, today: Self.today, released: start.adding(days: 7)) == "Semana leve · 58 km")
        #expect(WatchFaceBuilder.nextWeekText(plan: plan, today: start.adding(days: 7), released: start.adding(days: 14)) == nil)
        #expect(WatchFaceBuilder.nextWeekText(plan: plan, today: Self.today, released: start) == nil)
        #expect(WatchFaceBuilder.nextWeekText(plan: nil, today: Self.today, released: start.adding(days: 7)) == nil)
    }


    private static func vo2Steps() -> [PlannedStep] {
        [
            PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 330, slowest: 345)),
            PlannedStep(kind: .other, repeats: 5, children: [
                PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 240, slowest: 246)),
                PlannedStep(kind: .rest, seconds: 150),
            ]),
        ]
    }

    private static func vo2Workout() -> TrainerWorkout {
        TrainerWorkout(
            day: today, kind: .vo2max, title: "VO2 8 km", totalMeters: 8_000,
            steps: [TrainerStep(kind: .warmup, meters: 3_000), TrainerStep(kind: .work, repeats: 5, meters: 1_000, restSeconds: 150, method: .intervals)],
            rationale: ""
        )
    }

    @Test func runUsesSentRecordForCourseAndSendsBlocks() throws {
        let plan = Self.plan(Self.today, meters: 8_000, steps: Self.vo2Steps())
        var record = TrainerSentRecord(workoutId: plan.id, signature: "x", day: Self.today.iso, kind: .run)
        record.courseTargets = CourseAdjustment(targets: [
            CourseTarget(startMeters: 3_000, meters: 1_000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 8),
        ])

        let run = try #require(WatchFaceBuilder.run(plan: plan, workout: Self.vo2Workout(), record: record, today: Self.today))

        #expect(run.v == 2)
        #expect(run.day == Self.today.iso)
        #expect(run.total == 8_000)
        #expect(run.steps.count == 11)
        #expect(run.label == "VO2")
        #expect(run.steps[0][10] == 2)
        #expect(run.steps[1] == [2, 1_000, 0, 246, 240, 1, 1, 1, 5, 0, 5])
        #expect(run.steps[2][10] == 0)
        #expect(run.steps.allSatisfy { $0[9] == 0 })
        #expect(run.blocks == [
            WatchFaceRunBlock(kind: 0, meters: 3_000, slow: 345, fast: 330, reps: 0, name: "Aquec. 3 km"),
            WatchFaceRunBlock(kind: 2, meters: 5_000, slow: 238, fast: 232, reps: 5, name: "5 × 1 km"),
        ])
    }

    @Test func runWithoutSentRecordFallsBackToGarminStructure() throws {
        let plan = Self.plan(Self.today, meters: 8_000, steps: Self.vo2Steps())
        let other = TrainerSentRecord(workoutId: plan.id + 1, signature: "x", day: Self.today.iso, kind: .run, courseTargets: CourseAdjustment(targets: [
            CourseTarget(startMeters: 3_000, meters: 1_000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 8),
        ]))

        let run = try #require(WatchFaceBuilder.run(plan: plan, workout: Self.vo2Workout(), record: other, today: Self.today))

        #expect(run.blocks.map(\.name) == ["Aquec. 3 km", "5 × 1 km"])
        #expect(run.label == "TREINO")
        #expect(run.steps.allSatisfy { $0[6] == 0 && $0[10] == 0 })
    }

    @Test func runIsLeftOutWithoutRunToday() {
        let tomorrow = Self.plan(Self.today.adding(days: 1), meters: 8_000, steps: Self.vo2Steps())

        #expect(WatchFaceBuilder.run(plan: nil, workout: nil, record: nil, today: Self.today) == nil)
        #expect(WatchFaceBuilder.run(plan: tomorrow, workout: nil, record: nil, today: Self.today) == nil)
    }

    private static func earned(_ id: String, title: String, day: Day, activityId: Int64?) -> PlanBadgeEarned {
        PlanBadgeEarned(id: id, block: "2026-09-07", kind: .long, title: title, day: day, activityId: activityId)
    }

    @Test func badgeKeepsOnlyTheLatestEarnedToday() throws {
        let earned = [
            Self.earned("long-15", title: "Longão 15 km", day: Self.today.adding(days: -1), activityId: 30),
            Self.earned("long-20", title: "Longão 20 km", day: Self.today, activityId: 40),
            Self.earned("record-21097", title: "Recorde da meia", day: Self.today, activityId: 41),
            Self.earned("strength-4", title: "4 semanas de força", day: Self.today, activityId: nil),
        ]

        let badge = try #require(WatchFaceBuilder.badge(earned: earned, streak: 7, today: Self.today))

        #expect(badge == WatchFaceBadge(title: "Recorde da meia", day: Self.today.iso, streak: 7))
        #expect(WatchFaceBuilder.badge(earned: earned, streak: 0, today: Self.today)?.streak == nil)
        #expect(WatchFaceBuilder.badge(earned: earned, streak: 7, today: Self.today.adding(days: 1)) == nil)
        #expect(WatchFaceBuilder.badge(earned: [], streak: 7, today: Self.today) == nil)
    }

    @Test func faceWithOnlyTheBadgeIsSent() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        let badge = WatchFaceBadge(title: "Longão 20 km", day: Self.today.iso, streak: 3)

        let face = WatchFaceBuilder.face(context: context, summary: .empty, today: Self.today, planned: [], weeklyGoalKm: 0, badge: badge)

        #expect(face?.badge == badge)
    }

    @Test func todaysRunLeavesTheListOnceItIsRecorded() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        let runs = [WatchNextRun(day: Self.today.iso, title: "Rodagem 10 km"), WatchNextRun(day: Self.today.adding(days: 1).iso, title: "Longão 20 km")]
        #expect(WatchFaceBuilder.pendingRuns(runs, context: context, today: Self.today) == runs)

        for (id, type) in [(1, "strength_training"), (2, "running")] {
            let record = ActivityRecord(activityId: Int64(id), typeKey: type, name: "Treino", start: .now, distance: 10_000, duration: 3_000, movingDuration: 3_000)
            record.localDay = Self.today.iso
            context.insert(record)
            try context.save()
            #expect(WatchFaceBuilder.pendingRuns(runs, context: context, today: Self.today) == (type == "running" ? Array(runs.dropFirst()) : runs))
        }
    }

    @Test func nextRaceIsTheClosestOneAndUsesThePrediction() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        let goal = WatchGoalLine(name: "META 10K", day: "2026-12-20", goalSeconds: 2_400, predictionSeconds: 2_484)
        #expect(WatchFaceBuilder.nextRace(context: context, target: nil, targetPrediction: nil, goal: goal, today: Self.today) == WatchNextRace(name: "META 10K", day: "2026-12-20", prediction: 2_484))
        #expect(WatchFaceBuilder.nextRace(context: context, target: nil, targetPrediction: 9, goal: nil, today: Self.today) == nil)

        let target = RaceRecord(name: "Meia", day: "2027-04-04", distance: 21_097.5)
        target.goalSeconds = 5_400
        context.insert(target)
        context.insert(RaceRecord(name: "Passada", day: "2026-11-12", distance: 10_000))
        try context.save()
        #expect(WatchFaceBuilder.nextRace(context: context, target: target, targetPrediction: 5_699.6, goal: nil, today: Self.today) == WatchNextRace(name: "Meia", day: "2027-04-04", prediction: 5_700))

        context.insert(RaceRecord(name: "10 km", day: "2026-11-29", distance: 10_000))
        try context.save()
        #expect(WatchFaceBuilder.nextRace(context: context, target: target, targetPrediction: 5_700, goal: nil, today: Self.today) == WatchNextRace(name: "10 km", day: "2026-11-29", prediction: nil))
    }
}
