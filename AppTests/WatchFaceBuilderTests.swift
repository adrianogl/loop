import Foundation
import Insights
import GarminAPI
import Testing
import TrainingCore
import RemoteSync
import WorkoutAnalysis
@testable import trAIning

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

        #expect(WatchFaceBuilder.nextWeekText(plan: plan, today: Self.today) == "Construção · 58 km")
        #expect(WatchFaceBuilder.nextWeekText(plan: light, today: Self.today) == "Semana leve · 58 km")
        #expect(WatchFaceBuilder.nextWeekText(plan: plan, today: start.adding(days: 7)) == nil)
        #expect(WatchFaceBuilder.nextWeekText(plan: nil, today: Self.today) == nil)
    }

    private static let zone = TimeZone(identifier: "America/Sao_Paulo")!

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

    private static func entries(hour: Int) -> DayAdjustEntries {
        DayAdjustEntries(
            day: today, hour: hour, origin: .usual, score: 80, temperature: 18, dewPoint: 14, radiation: nil, hotSessions: 0, heavyLegs: false,
            computedAt: .now
        )
    }

    @Test func runUsesSentRecordForCourseAndAppliedHour() throws {
        let plan = Self.plan(Self.today, meters: 8_000, steps: Self.vo2Steps())
        var record = TrainerSentRecord(workoutId: plan.id, signature: "x", day: Self.today.iso, kind: .run, dayAdjust: Self.entries(hour: 7))
        record.heatShare = WeatherAdjustment.heatShare(temperature: 18, dewPoint: 14)
        record.courseTargets = CourseAdjustment(targets: [
            CourseTarget(startMeters: 3_000, meters: 1_000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 8),
        ])
        let weather = (5..<22).map { HourlyWeather(hour: $0, temperature: $0 <= 7 ? 18 : 30, dewPoint: 14) }

        let run = try #require(WatchFaceBuilder.run(
            plan: plan, workout: Self.vo2Workout(), record: record, weather: weather, today: Self.today, timeZone: Self.zone
        ))

        #expect(run.v == 1)
        #expect(run.day == Self.today.iso)
        #expect(run.total == 8_000)
        #expect(run.steps.count == 11)
        #expect(run.label == "VO2")
        #expect(run.steps[0][10] == 2)
        #expect(run.steps[1] == [2, 1_000, 0, 246, 240, 0, 1, 1, 5, 1, 5])
        #expect(run.steps[2][10] == 0)
        #expect(run.ring == Array(repeating: [1, 1_000], count: 5))
        #expect(run.heat.first?[1] == 0)
        #expect((run.heat.last?[1] ?? 0) > 0)
    }

    @Test func runWithoutSentRecordFallsBackToGarminStructure() throws {
        let plan = Self.plan(Self.today, meters: 8_000, steps: Self.vo2Steps())
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.zone
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 9)))
        let other = TrainerSentRecord(workoutId: plan.id + 1, signature: "x", day: Self.today.iso, kind: .run, courseTargets: CourseAdjustment(targets: [
            CourseTarget(startMeters: 3_000, meters: 1_000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 8),
        ]))
        let weather = (5..<22).map { HourlyWeather(hour: $0, temperature: 20, dewPoint: 14) }

        let run = try #require(WatchFaceBuilder.run(
            plan: plan, workout: Self.vo2Workout(), record: other, weather: weather, today: Self.today, now: now, timeZone: Self.zone
        ))

        #expect(run.ring.count == 5)
        #expect(run.label == "TREINO")
        #expect(run.steps.allSatisfy { $0[6] == 0 && $0[10] == 0 })
        let nine = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 9)))
        #expect(run.heat.first?[0] == Int(nine.timeIntervalSince1970))
    }

    @Test func runIsLeftOutWithoutRunToday() {
        let tomorrow = Self.plan(Self.today.adding(days: 1), meters: 8_000, steps: Self.vo2Steps())

        #expect(WatchFaceBuilder.run(plan: nil, workout: nil, record: nil, weather: [], today: Self.today) == nil)
        #expect(WatchFaceBuilder.run(plan: tomorrow, workout: nil, record: nil, weather: [], today: Self.today) == nil)
    }
}
