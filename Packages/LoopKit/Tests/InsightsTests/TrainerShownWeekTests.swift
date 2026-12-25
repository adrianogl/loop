import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerShownWeekTests {
    private let monday = Day(year: 2026, month: 12, day: 7)

    private func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private func noon(_ offset: Int) -> Date {
        let day = day(offset)
        return Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))!
    }

    private func workout(_ offset: Int, _ kind: TrainerDayKind, _ meters: Double) -> TrainerWorkout {
        TrainerWorkout(day: day(offset), kind: kind, title: "\(kind.rawValue) \(meters)", totalMeters: meters, steps: [], rationale: "")
    }

    private func plan() -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 70_000, longMeters: 20_000, thresholdFocus: "", vo2Focus: "")],
            workouts: [
                workout(0, .easy, 10_000), workout(1, .threshold, 11_000), workout(2, .easy, 10_000), workout(3, .vo2max, 9_000),
                workout(4, .easy, 10_000), workout(5, .long, 20_000), workout(6, .off, 0),
            ],
            versions: []
        )
    }

    private func history(_ days: [Int]) -> TrainerHistory {
        TrainerHistory(runs: days.map { TrainerRun(activityId: Int64($0 + 1), day: day($0), meters: 10_000, seconds: 3_000, kind: .easy) })
    }

    private func reordered(_ plan: TrainerPlan, today: Int, done: [Int] = [0], _ change: (inout TrainerReorderDraft) -> Void) -> TrainerPlan {
        var draft = TrainerEngine.reorderDraft(
            plan, strength: nil, today: day(today), doneDays: Set(done.map(day)), strengthDoneDays: [],
            original: TrainerEngine.weekOriginal(plan, week: monday, history: history(done), today: day(today))
        )!
        change(&draft)
        return TrainerEngine.reorderWeek(plan, draft: draft, now: noon(today))
    }

    private func shiftedWeek() -> TrainerPlan {
        var plan = plan()
        plan.weekOriginals = [monday: plan.workouts]
        plan.workouts = [
            workout(0, .easy, 10_000), workout(1, .off, 0), workout(2, .off, 0), workout(3, .easy, 10_000),
            workout(4, .vo2max, 9_000), workout(5, .easy, 10_000), workout(6, .long, 20_000),
        ]
        plan.weeks[0].plannedMeters = 59_000
        return plan
    }

    private func kind(_ plan: TrainerPlan, _ offset: Int) -> TrainerDayKind? {
        plan.workouts.first { $0.day == day(offset) }?.kind
    }

    @Test func workoutLeftOutOfTheNewWeekShowsAsMissedAndCountsItsDistance() {
        let history = history([0, 3])
        let shown = TrainerEngine.showingMissedWorkouts(shiftedWeek(), history: history, today: day(4))
        let missed = shown.workouts.first { $0.day == day(1) }

        #expect(missed?.kind == .threshold)
        #expect(missed.map { TrainerEngine.status(of: $0, history: history, today: day(4), plan: shown).status } == .missed)
        #expect(kind(shown, 2) == .off)
        #expect(shown.weeks[0].plannedMeters == 70_000)
        #expect(shown.workouts.reduce(0) { $0 + $1.totalMeters } == 70_000)
    }

    @Test func movedWorkoutIsNotCountedTwice() {
        let moved = reordered(plan(), today: 2) { $0.place(.planned(day(1)), on: day(6)) }
        let shown = TrainerEngine.showingMissedWorkouts(moved, history: history([0]), today: day(2))

        #expect(kind(moved, 1) == .off)
        #expect(shown == moved)
    }

    @Test(arguments: [1, 4]) func workoutRemovedBeforeItsDayIsNeverMissed(today: Int) {
        let removed = reordered(plan(), today: 1) { $0.remove(.planned(day(3))) }
        let shown = TrainerEngine.showingMissedWorkouts(removed, history: history([0, 1, 2]), today: day(today))

        #expect(kind(removed, 3) == .off)
        #expect(shown == removed)
    }

    @Test func workoutDroppedAfterItsDayIsMissed() {
        let filled = reordered(plan(), today: 2) { $0.place(.planned(day(1)), on: day(3)) }
        let dropped = reordered(filled, today: 2) { $0.place(.original(day(3)), on: day(3)) }
        let shown = TrainerEngine.showingMissedWorkouts(dropped, history: history([0]), today: day(2))

        #expect(kind(filled, 1) == .off)
        #expect(kind(dropped, 3) == .vo2max)
        #expect(kind(shown, 1) == .threshold)
        #expect(shown.weeks[0].plannedMeters == 70_000)
    }

    @Test func missedDayOfTheSameKindTakesTheMissFromTheFutureOne() {
        var plan = plan()
        plan.weekOriginals = [monday: plan.workouts]
        plan.workouts[2] = workout(2, .off, 0)
        plan.workouts[4] = workout(4, .off, 0)
        plan.workouts[6] = workout(6, .easy, 10_000)
        plan.weeks[0].plannedMeters = 60_000
        let shown = TrainerEngine.showingMissedWorkouts(plan, history: history([0, 1]), today: day(3))

        #expect(kind(shown, 2) == .easy)
        #expect(kind(shown, 4) == .off)
        #expect(shown.weeks[0].plannedMeters == 70_000)
    }

    @Test func dayWithARunIsNeverMissed() {
        let shown = TrainerEngine.showingMissedWorkouts(shiftedWeek(), history: history([0, 1, 3]), today: day(4))

        #expect(shown == shiftedWeek())
    }

    @Test func dayCorrectedByTheRunnerIsNotMissedWithoutTheRunInHistory() {
        var plan = shiftedWeek()
        plan.replacedDays = [day(1)]

        #expect(TrainerEngine.showingMissedWorkouts(plan, history: history([]), today: day(4)) == plan)
    }

    @Test func missedWorkoutLowersTheWeekInTheStreak() {
        let history = history([0, 3])
        let raw = shiftedWeek()
        let shown = TrainerEngine.showingMissedWorkouts(raw, history: history, today: day(4))
        let schedule = PlanStrengthSchedule(mfit: [], plan: nil, pauses: .none)

        #expect(PlanStreak.weeks(plan: raw, history: history, strength: schedule, today: day(4)).first?.plannedMeters == 59_000)
        #expect(PlanStreak.weeks(plan: shown, history: history, strength: schedule, today: day(4)).first?.plannedMeters == 70_000)
    }

    @Test func weekWithASavedOriginalIsLeftAlone() {
        let plan = shiftedWeek()

        #expect(TrainerEngine.keepingWeekOriginal(plan, history: history([0]), today: day(4)) == plan)
    }
}
