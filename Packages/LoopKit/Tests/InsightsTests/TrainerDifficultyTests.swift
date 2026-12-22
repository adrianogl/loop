import Foundation
@testable import Insights
import Testing
import LoopCore

@Suite struct TrainerDifficultyTests {
    private let today = Day(year: 2026, month: 11, day: 18)
    private var weekStart: Day { today.weekStart(startingOn: .monday) }

    private func run(_ id: Int64, day: Day, zoneMinutes: [Double]?) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: 10_000, seconds: 3_000, kind: .easy, zoneSeconds: zoneMinutes?.map { $0 * 60 })
    }

    private func steady(_ day: Day, _ kind: TrainerDayKind, meters: Double, pace: Double = 300) -> TrainerWorkout {
        TrainerWorkout(day: day, kind: kind, title: "", totalMeters: meters, steps: [], paceLow: pace, paceHigh: pace, rationale: "")
    }

    @Test func plannedLoadSumsWarmupBlocksAndRests() throws {
        let workout = TrainerWorkout(
            day: today, kind: .threshold, title: "Limiar", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 350, paceHigh: 370),
                TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 270, paceHigh: 280, method: .cruiseIntervals),
                TrainerStep(kind: .recovery, repeats: 2, meters: 0, restSeconds: 90),
            ],
            rationale: ""
        )
        let load = try #require(TrainerDifficulty.plannedLoad(workout, fallback: nil))
        #expect(abs(load.minutes(in: 1) - 3) < 0.001)
        #expect(abs(load.minutes(in: 2) - 18) < 0.001)
        #expect(abs(load.minutes(in: 4) - 27.5) < 0.001)
        #expect(abs(load.value - (3 * 1 + 18 * 2 + 27.5 * 4)) < 0.001)
        #expect(load.intensity == .hard)
    }

    @Test func recoveryOnTheMoveCountsAsZoneOne() throws {
        let workout = TrainerWorkout(
            day: today, kind: .vo2max, title: "VO2", totalMeters: 4_000,
            steps: [
                TrainerStep(kind: .work, repeats: 5, meters: 400, paceLow: 230, paceHigh: 240, method: .intervals),
                TrainerStep(kind: .recovery, repeats: 5, meters: 400, paceLow: 400, paceHigh: 420),
            ],
            rationale: ""
        )
        let load = try #require(TrainerDifficulty.plannedLoad(workout, fallback: nil))
        #expect(abs(load.minutes(in: 1) - 2 * 410 / 60) < 0.001)
        #expect(abs(load.minutes(in: 5) - 2 * 235 / 60) < 0.001)
    }

    @Test func plannedLoadNeedsAPace() {
        let workout = TrainerWorkout(day: today, kind: .easy, title: "Rodagem", totalMeters: 8_000, steps: [], rationale: "")
        #expect(TrainerDifficulty.plannedLoad(workout, fallback: nil) == nil)
        let load = TrainerDifficulty.plannedLoad(workout, fallback: PaceBand(fastest: 360, slowest: 390))
        #expect(load.map { abs($0.minutes(in: 2) - 50) < 0.001 } == true)
    }

    @Test func doneLoadUsesTheRealZones() throws {
        let load = try #require(TrainerDifficulty.doneLoad(run(1, day: today, zoneMinutes: [5, 60, 20, 10, 0])))
        #expect(load.value == 5 + 120 + 60 + 40)
        #expect(TrainerDifficulty.doneLoad(run(2, day: today, zoneMinutes: nil)) == nil)
        #expect(TrainerDifficulty.doneLoad(run(3, day: today, zoneMinutes: [0, 0, 0, 0, 0])) == nil)
    }

    @Test func sameDayRunsSumTheirZones() throws {
        let combined = try #require(TrainerEngine.dayRun([
            run(1, day: today, zoneMinutes: [0, 30, 0, 0, 0]), run(2, day: today, zoneMinutes: [10, 20, 5, 0, 0]),
        ], on: today))
        #expect(combined.zoneSeconds == [600, 3_000, 300, 0, 0])
    }

    @Test func intensityComesFromTheShareAboveZ3AndZ4() {
        #expect(TrainerLoad(zoneMinutes: [5, 55, 0, 0, 0]).intensity == .light)
        #expect(TrainerLoad(zoneMinutes: [0, 54, 6, 0, 0]).intensity == .moderate)
        #expect(TrainerLoad(zoneMinutes: [0, 55, 5, 0, 0]).intensity == .light)
        #expect(TrainerLoad(zoneMinutes: [0, 50, 4, 6, 0]).intensity == .hard)
        #expect(TrainerLoad(zoneMinutes: [0, 50, 4, 3, 3]).intensity == .hard)
        #expect(TrainerLoad(zoneMinutes: [0, 50, 6, 3, 1]).intensity == .moderate)
        #expect(TrainerLoad(zoneMinutes: [0, 0, 0, 0, 0]).intensity == .light)
    }

    @Test func longEasyRunIsLightWithAHighLoad() throws {
        let long = try #require(TrainerDifficulty.plannedLoad(steady(today, .long, meters: 20_000), fallback: nil))
        #expect(long.intensity == .light)
        #expect(TrainerDifficulty.workoutScore(long.value) == 6)
    }

    @Test func fixedScaleRoundsAndClamps() {
        #expect(TrainerDifficulty.workoutScore(0) == 1)
        #expect(TrainerDifficulty.workoutScore(105) == 3)
        #expect(TrainerDifficulty.workoutScore(122.5) == 4)
        #expect(TrainerDifficulty.workoutScore(500) == 10)
        #expect(TrainerDifficulty.weekScore(750) == 6)
        #expect(TrainerDifficulty.weekScore(2_000) == 10)
        #expect(TrainerDifficulty.weekScore(10) == 1)
    }

    @Test func scoreNeedsNoHistory() throws {
        let difficulty = try #require(TrainerDifficulty.workout(steady(today, .easy, meters: 10_000), run: nil, planWorkouts: [], fallback: nil))
        #expect(difficulty.plannedScore == 3)
        #expect(difficulty.plannedIntensity == .light)
    }

    @Test func runWithoutHeartRateKeepsOnlyThePlan() throws {
        let difficulty = try #require(TrainerDifficulty.workout(
            steady(today, .easy, meters: 10_000), run: run(1, day: today, zoneMinutes: nil), planWorkouts: [], fallback: nil
        ))
        #expect(difficulty.ran)
        #expect(!difficulty.hasHeartRate)
        #expect(difficulty.doneScore == nil)
        #expect(difficulty.doneIntensity == nil)
        #expect(difficulty.reason == nil)
    }

    @Test func comparesWithTheClosestPlanWorkoutsBelowAndAbove() throws {
        let target = steady(today, .long, meters: 12_000)
        let plan = [
            steady(today.adding(days: -2), .easy, meters: 4_000), steady(today.adding(days: 1), .easy, meters: 9_000), target,
            steady(today.adding(days: 3), .threshold, meters: 16_000), steady(today.adding(days: 4), .long, meters: 20_000),
            steady(today.adding(days: 5), .optionalEasy, meters: 13_000),
        ]
        let difficulty = try #require(TrainerDifficulty.workout(target, run: nil, planWorkouts: plan, fallback: nil))
        #expect(difficulty.plannedScore == 3)
        #expect(difficulty.lighter == TrainerDifficultyComparison(workout: plan[0], score: 1))
        #expect(difficulty.heavier == TrainerDifficultyComparison(workout: plan[3], score: 5))
        #expect(!difficulty.longestOfWeek)
    }

    @Test func flagsTheLongestWorkoutOfTheWeek() throws {
        let long = steady(weekStart.adding(days: 5), .long, meters: 20_000)
        let plan = [steady(weekStart, .easy, meters: 10_000), steady(weekStart.adding(days: 1), .threshold, meters: 11_000), long]
        let difficulty = try #require(TrainerDifficulty.workout(long, run: nil, planWorkouts: plan, fallback: nil))
        #expect(difficulty.longestOfWeek)
    }

    @Test func explainsWhenTheIntensityChanged() throws {
        let workout = steady(today, .long, meters: 18_000)
        let done = run(1, day: today, zoneMinutes: [0, 60, 34, 0, 0])
        let difficulty = try #require(TrainerDifficulty.workout(workout, run: done, planWorkouts: [], fallback: nil))
        #expect(difficulty.plannedIntensity == .light)
        #expect(difficulty.doneIntensity == .moderate)
        #expect(difficulty.reason == TrainerDifficultyReason(zone: 3, doneMinutes: 34, plannedMinutes: 0))
    }

    @Test func explainsWhenTheLoadDiffersByTwoPoints() throws {
        let workout = steady(today, .easy, meters: 10_000)
        let same = try #require(TrainerDifficulty.workout(workout, run: run(1, day: today, zoneMinutes: [0, 55, 0, 0, 0]), planWorkouts: [], fallback: nil))
        #expect(same.reason == nil)
        let longer = try #require(TrainerDifficulty.workout(workout, run: run(2, day: today, zoneMinutes: [5, 90, 0, 0, 0]), planWorkouts: [], fallback: nil))
        #expect(longer.doneScore == 5)
        #expect(longer.reason == TrainerDifficultyReason(zone: 2, doneMinutes: 90, plannedMinutes: 50))
    }

    @Test func weekAddsDoneDaysAndUpcomingPlans() throws {
        let start = weekStart
        let plan = [
            steady(start, .easy, meters: 10_000),
            steady(start.adding(days: 1), .easy, meters: 10_000),
            steady(start.adding(days: 2), .optionalEasy, meters: 6_000),
            steady(start.adding(days: 3), .easy, meters: 10_000),
            steady(start.adding(days: 4), .off, meters: 0),
            steady(start.adding(days: 5), .long, meters: 20_000),
        ]
        let runs = [
            TrainerRun(activityId: 1, day: start, meters: 10_000, seconds: 3_000, kind: .easy, zoneSeconds: [0, 3_000, 1_800, 0, 0]),
            TrainerRun(activityId: 2, day: start.adding(days: 2), meters: 6_000, seconds: 1_800, kind: .easy),
        ]
        let week = try #require(TrainerDifficulty.week(
            start: start, workouts: plan, matchedRuns: [start: runs[0]], history: TrainerHistory(runs: runs), today: start.adding(days: 2),
            average: nil, fallback: nil
        ))
        #expect(week.days.map(\.state) == [.done, .missed, .done, .upcoming, .rest, .upcoming, .rest])
        #expect(week.plannedScore == 4)
        #expect(week.score == 4)
        #expect(week.days[0].score == 5)
        #expect(week.days[0].intensity == .moderate)
        #expect(week.days[2].score == 2)
        #expect(week.days[0].doneScore == 5)
        #expect(week.days[0].plannedScore != nil)
        #expect(week.days[2].doneScore == nil)
        #expect(week.days[2].plannedScore == 2)
        #expect(week.days[5].doneScore == nil)
        #expect(week.days[5].intensity == .light)
        #expect(week.average == nil)
    }

    @Test func todayNotDoneShowsThePlannedLoad() throws {
        let long = steady(today, .long, meters: 20_000)
        let week = try #require(TrainerDifficulty.week(
            start: weekStart, workouts: [long], matchedRuns: [:], history: TrainerHistory(runs: []), today: today, average: nil, fallback: nil
        ))
        let day = try #require(week.days.first { $0.isToday })
        #expect(day.state == .upcoming)
        #expect(day.score == 6)
        #expect(day.intensity == .light)
    }

    @Test func movedWorkoutCountsOnItsPlannedDayAndTheHostDayIsNotMissed() throws {
        let start = weekStart
        let threshold = TrainerWorkout(
            day: start.adding(days: 1), kind: .threshold, title: "Limiar", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 350, paceHigh: 370),
                TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 270, paceHigh: 280, method: .cruiseIntervals),
            ],
            rationale: ""
        )
        let easy = steady(start.adding(days: 2), .easy, meters: 8_000, pace: 375)
        let moved = TrainerRun(activityId: 1, day: easy.day, meters: 9_000, seconds: 2_800, kind: .tempo, zoneSeconds: [0, 1_080, 0, 1_650, 0])
        let week = try #require(TrainerDifficulty.week(
            start: start, workouts: [threshold, easy], matchedRuns: [threshold.day: moved], history: TrainerHistory(runs: [moved]),
            today: easy.day, average: nil, fallback: nil
        ))
        #expect(week.days[1].state == .done)
        #expect(week.days[1].kind == .threshold)
        #expect(week.days[1].intensity == .hard)
        #expect(week.days[1].score == TrainerDifficulty.workoutScore(18 * 2 + 27.5 * 4))
        #expect(week.days[2].state == .rest)
        #expect(week.days[2].score == nil)
        #expect(!week.days.contains { $0.state == .missed })
    }

    @Test func averageUsesTheClosedWeeksWithHeartRate() {
        func history(weeks: Int) -> TrainerHistory {
            TrainerHistory(runs: (1...weeks).map { back in
                run(Int64(back), day: weekStart.adding(days: -back * 7 + 1), zoneMinutes: [0, 250, 0, 0, 0])
            } + [run(99, day: today, zoneMinutes: [0, 2_000, 0, 0, 0])])
        }
        #expect(TrainerDifficulty.weekAverage(history: history(weeks: 3), weekStart: weekStart) == nil)
        #expect(TrainerDifficulty.weekAverage(history: history(weeks: 4), weekStart: weekStart) == 4)
        #expect(TrainerDifficulty.weekAverage(history: history(weeks: 10), weekStart: weekStart) == 4)
    }
}
