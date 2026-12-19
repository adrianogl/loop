import Foundation
@testable import Insights
import Testing
import LoopCore

@Suite struct TrainerDifficultyTests {
    private let today = Day(year: 2026, month: 11, day: 18)
    private var weekStart: Day { today.weekStart(startingOn: .monday) }

    private func run(_ id: Int64, daysAgo: Int, zoneMinutes: [Double]?) -> TrainerRun {
        TrainerRun(
            activityId: id, day: today.adding(days: -daysAgo), meters: 10_000, seconds: 3_000, kind: .easy,
            zoneSeconds: zoneMinutes?.map { $0 * 60 }
        )
    }

    private func history(loads: [Double], spacing: Int = 3) -> TrainerHistory {
        TrainerHistory(runs: loads.enumerated().map { index, load in
            run(Int64(index + 1), daysAgo: (index + 1) * spacing, zoneMinutes: [0, load / 2, 0, 0, 0])
        })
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
        let load = try #require(TrainerDifficulty.doneLoad(run(1, daysAgo: 1, zoneMinutes: [5, 60, 20, 10, 0])))
        #expect(load.value == 5 + 120 + 60 + 40)
        #expect(TrainerDifficulty.doneLoad(run(2, daysAgo: 1, zoneMinutes: nil)) == nil)
        #expect(TrainerDifficulty.doneLoad(run(3, daysAgo: 1, zoneMinutes: [0, 0, 0, 0, 0])) == nil)
    }

    @Test func sameDayRunsSumTheirZones() throws {
        let first = run(1, daysAgo: 0, zoneMinutes: [0, 30, 0, 0, 0])
        let second = run(2, daysAgo: 0, zoneMinutes: [10, 20, 5, 0, 0])
        let combined = try #require(TrainerEngine.dayRun([first, second], on: today))
        #expect(combined.zoneSeconds == [600, 3_000, 300, 0, 0])
    }

    @Test func scoreIsRelativeToThe95thPercentileOf90Days() {
        let loads = (1...20).map { Double($0 * 10) }
        let references = TrainerDifficulty.references(history: history(loads: loads), today: today, weekStart: weekStart)
        let reference = try? #require(references.run)
        #expect(reference.map { abs($0 - 190.5) < 0.001 } == true)
        #expect(TrainerDifficulty.score(114, reference: 190.5) == 6)
        #expect(TrainerDifficulty.score(400, reference: 190.5) == 10)
        #expect(TrainerDifficulty.score(1, reference: 190.5) == 1)
    }

    @Test func runsOlderThan90DaysStayOut() {
        let recent = history(loads: Array(repeating: 100, count: 9), spacing: 3)
        let old = run(99, daysAgo: 95, zoneMinutes: [0, 500, 0, 0, 0])
        let references = TrainerDifficulty.references(history: TrainerHistory(runs: recent.runs + [old]), today: today, weekStart: weekStart)
        #expect(references.runsWithHeartRate == 9)
        #expect(references.run == nil)
    }

    @Test func noScoreBelowTenRunsWithHeartRate() {
        var runs = history(loads: Array(repeating: 100, count: 9)).runs
        runs.append(run(50, daysAgo: 2, zoneMinutes: nil))
        let references = TrainerDifficulty.references(history: TrainerHistory(runs: runs), today: today, weekStart: weekStart)
        #expect(references.run == nil)
        let workout = TrainerWorkout(day: today, kind: .easy, title: "Rodagem", totalMeters: 8_000, steps: [], paceLow: 360, paceHigh: 390, rationale: "")
        let difficulty = TrainerDifficulty.workout(workout, run: nil, planWorkouts: [], references: references, fallback: nil)
        #expect(difficulty?.plannedScore == nil)
        #expect(difficulty?.planned.value ?? 0 > 0)
    }

    @Test func bandsFollowTheScore() {
        #expect([1, 3, 4, 6, 7, 8, 9, 10].map(TrainerDifficulty.band) == [.light, .light, .moderate, .moderate, .hard, .hard, .veryHard, .veryHard])
    }

    @Test func runWithoutHeartRateHasNoCost() throws {
        let references = TrainerDifficultyReferences(run: 200, week: nil, weekAverage: nil, runsWithHeartRate: 20)
        let workout = TrainerWorkout(day: today, kind: .easy, title: "Rodagem", totalMeters: 8_000, steps: [], paceLow: 360, paceHigh: 390, rationale: "")
        let difficulty = try #require(TrainerDifficulty.workout(workout, run: run(1, daysAgo: 0, zoneMinutes: nil), planWorkouts: [], references: references, fallback: nil))
        #expect(difficulty.ran)
        #expect(!difficulty.hasHeartRate)
        #expect(difficulty.doneScore == nil)
        #expect(difficulty.plannedScore == 5)
    }

    @Test func comparesWithTheClosestPlanWorkoutsBelowAndAbove() throws {
        let references = TrainerDifficultyReferences(run: 200, week: nil, weekAverage: nil, runsWithHeartRate: 20)
        func easy(_ offset: Int, _ meters: Double) -> TrainerWorkout {
            TrainerWorkout(day: today.adding(days: offset), kind: .long, title: "Longão", totalMeters: meters, steps: [], paceLow: 300, paceHigh: 300, rationale: "")
        }
        let target = easy(0, 12_000)
        let plan = [easy(1, 4_000), easy(2, 9_000), target, easy(3, 16_000), easy(4, 20_000),
                    TrainerWorkout(day: today.adding(days: 5), kind: .optionalEasy, title: "Opcional", totalMeters: 10_000, steps: [], paceLow: 300, paceHigh: 300, rationale: "")]
        let difficulty = try #require(TrainerDifficulty.workout(target, run: nil, planWorkouts: plan, references: references, fallback: nil))
        #expect(difficulty.plannedScore == 6)
        #expect(difficulty.lighter == TrainerDifficultyComparison(workout: plan[1], score: 5))
        #expect(difficulty.heavier == TrainerDifficultyComparison(workout: plan[3], score: 8))
    }

    @Test func explainsTheZoneThatChangedMost() throws {
        let references = TrainerDifficultyReferences(run: 300, week: nil, weekAverage: nil, runsWithHeartRate: 20)
        let workout = TrainerWorkout(
            day: today, kind: .long, title: "Longão", totalMeters: 18_000,
            steps: [
                TrainerStep(kind: .steady, meters: 12_000, paceLow: 290, paceHigh: 300),
                TrainerStep(kind: .work, meters: 6_000, paceLow: 266, paceHigh: 272, method: .racePace),
            ],
            rationale: ""
        )
        let planned = try #require(TrainerDifficulty.plannedLoad(workout, fallback: nil))
        #expect(Int(planned.minutes(in: 2).rounded()) == 59)
        #expect(Int(planned.minutes(in: 3).rounded()) == 27)
        let done = run(1, daysAgo: 0, zoneMinutes: [0, 45, 41, 0, 0])
        let difficulty = try #require(TrainerDifficulty.workout(workout, run: done, planWorkouts: [], references: references, fallback: nil))
        #expect(difficulty.plannedScore == 7)
        #expect(difficulty.doneScore == 7)
        #expect(difficulty.reason == nil)

        let harder = run(2, daysAgo: 0, zoneMinutes: [0, 45, 41, 15, 0])
        let heavier = try #require(TrainerDifficulty.workout(workout, run: harder, planWorkouts: [], references: references, fallback: nil))
        #expect(heavier.doneScore == 9)
        #expect(heavier.reason == TrainerDifficultyReason(zone: 4, doneMinutes: 15, plannedMinutes: 0))
    }

    @Test func weekAddsDoneDaysAndUpcomingPlans() throws {
        let start = weekStart
        let references = TrainerDifficultyReferences(run: 200, week: 1_000, weekAverage: 5, runsWithHeartRate: 20)
        func workout(_ offset: Int, _ kind: TrainerDayKind, meters: Double) -> TrainerWorkout {
            TrainerWorkout(day: start.adding(days: offset), kind: kind, title: "", totalMeters: meters, steps: [], paceLow: 300, paceHigh: 300, rationale: "")
        }
        let plan = [
            workout(0, .easy, meters: 10_000),
            workout(1, .easy, meters: 10_000),
            workout(2, .optionalEasy, meters: 6_000),
            workout(3, .easy, meters: 10_000),
            workout(4, .off, meters: 0),
            workout(5, .long, meters: 20_000),
        ]
        let runs = [
            TrainerRun(activityId: 1, day: start, meters: 10_000, seconds: 3_000, kind: .easy, zoneSeconds: [0, 3_000, 1_800, 0, 0]),
            TrainerRun(activityId: 2, day: start.adding(days: 2), meters: 6_000, seconds: 1_800, kind: .easy),
        ]
        let week = try #require(TrainerDifficulty.week(
            start: start, workouts: plan, matchedRuns: [start: runs[0]], history: TrainerHistory(runs: runs), today: start.adding(days: 2),
            references: references, fallback: nil
        ))
        #expect(week.days.map(\.state) == [.done, .missed, .done, .upcoming, .rest, .upcoming, .rest])
        #expect(week.plannedScore == 5)
        #expect(week.score == 6)
        #expect(week.days[0].score == 10)
        #expect(week.days[0].plannedScore == 5)
        #expect(week.days[2].score == 3)
        #expect(week.days[2].plannedScore == nil)
        #expect(week.days[2].isToday)
        #expect(week.heavierThanPlanned.map(\.day) == [start])
        #expect(week.average == 5)
    }

    @Test func movedWorkoutCountsOnItsPlannedDayAndTheHostDayIsNotMissed() throws {
        let start = weekStart
        let references = TrainerDifficultyReferences(run: 200, week: 1_000, weekAverage: 5, runsWithHeartRate: 20)
        let threshold = TrainerWorkout(
            day: start.adding(days: 1), kind: .threshold, title: "Limiar", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 350, paceHigh: 370),
                TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 270, paceHigh: 280, method: .cruiseIntervals),
            ],
            rationale: ""
        )
        let easy = TrainerWorkout(day: start.adding(days: 2), kind: .easy, title: "Rodagem", totalMeters: 8_000, steps: [], paceLow: 360, paceHigh: 390, rationale: "")
        let moved = TrainerRun(activityId: 1, day: easy.day, meters: 9_000, seconds: 2_800, kind: .tempo, zoneSeconds: [0, 1_080, 0, 1_650, 0])
        let week = try #require(TrainerDifficulty.week(
            start: start, workouts: [threshold, easy], matchedRuns: [threshold.day: moved], history: TrainerHistory(runs: [moved]),
            today: easy.day, references: references, fallback: nil
        ))
        let plannedThreshold = try #require(TrainerDifficulty.plannedLoad(threshold, fallback: nil)).value
        #expect(week.days[1].state == .done)
        #expect(week.days[1].kind == .threshold)
        #expect(week.days[1].plannedScore == TrainerDifficulty.score(plannedThreshold, reference: 200))
        #expect(week.days[1].score == TrainerDifficulty.score(18 * 2 + 27.5 * 4, reference: 200))
        #expect(week.days[2].state == .rest)
        #expect(week.days[2].score == nil)
        #expect(week.heavierThanPlanned.isEmpty)
        #expect(!week.days.contains { $0.state == .missed })
    }

    @Test func weekReferenceUsesClosedWeeksAndTheAverageOfTheLastEight() throws {
        var runs = history(loads: Array(repeating: 100, count: 12), spacing: 1).runs
        for back in 1...13 {
            let day = weekStart.adding(days: -back * 7 + 1)
            runs.append(TrainerRun(activityId: Int64(1_000 + back), day: day, meters: 10_000, seconds: 3_000, kind: .easy, zoneSeconds: [0, Double(back) * 600, 0, 0, 0]))
        }
        runs.append(TrainerRun(activityId: 2_000, day: today, meters: 10_000, seconds: 3_000, kind: .easy, zoneSeconds: [0, 60_000, 0, 0, 0]))
        let references = TrainerDifficulty.references(history: TrainerHistory(runs: runs), today: today, weekStart: weekStart)
        let week = try #require(references.week)
        #expect(week < 2_000)
        #expect(references.weekAverage != nil)
    }
}
