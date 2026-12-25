import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerDoneSwapTests {
    private let monday = Day(year: 2026, month: 12, day: 7)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let usual: [TrainerDayKind] = [.easy, .threshold, .easy, .vo2max, .easy, .long, .easy]

    private func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private func plan(_ kinds: [TrainerDayKind]) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Prova", date: day(90), distanceMeters: 15_000), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 70_000, longMeters: 20_000, thresholdFocus: "", vo2Focus: "")],
            workouts: kinds.enumerated().map { offset, kind in
                TrainerWorkout(
                    day: day(offset), kind: kind, title: "\(kind.rawValue) \(offset)",
                    totalMeters: kind == .off ? 0 : kind == .long ? 20_000 : 10_000, steps: [], rationale: ""
                )
            },
            versions: []
        )
    }

    private func run(_ offset: Int, _ kind: RunKind = .easy, meters: Double = 10_000) -> TrainerRun {
        TrainerRun(activityId: Int64(offset + 100), day: day(offset), meters: meters, seconds: meters * 0.3, kind: kind)
    }

    private func draft(_ plan: TrainerPlan, today: Int, runs: [TrainerRun]) throws -> TrainerReorderDraft {
        let done = Set(runs.map(\.day))
        return try #require(TrainerEngine.reorderDraft(plan, strength: nil, today: day(today), doneDays: done, strengthDoneDays: [], allowsNoDays: true))
    }

    private func detected(_ plan: TrainerPlan, today: Int, runs: [TrainerRun], kept: Set<Day> = []) throws -> TrainerDoneSwap? {
        TrainerEngine.detectedDoneSwap(
            plan, draft: try draft(plan, today: today, runs: runs), history: TrainerHistory(runs: runs), today: day(today), kept: kept
        )
    }

    private func kinds(_ plan: TrainerPlan) -> [TrainerDayKind] { plan.workouts.map(\.kind) }

    @Test func easyRunOnTheVO2DayTakesTomorrowsRunAndMovesTheLong() throws {
        let base = plan(usual)
        let swap = try #require(try detected(base, today: 3, runs: [run(0), run(3)]))
        let next = TrainerEngine.reorderWeek(base, draft: swap.draft, now: now)

        #expect(swap.choice == .workout(.planned(day(4))))
        #expect(swap.target == day(4))
        #expect(swap.longMove == day(6))
        #expect(kinds(next) == [.easy, .threshold, .easy, .easy, .vo2max, .easy, .long])
        #expect(next.workouts[3].title == "easy 4")
        #expect(next.workouts.map(\.totalMeters).reduce(0, +) == base.workouts.map(\.totalMeters).reduce(0, +))
        #expect(next.postponedLongs == [day(5)])
        #expect(next.replacedDays == [day(3)])
    }

    @Test func appliedSwapCountsAsDoneAndDoesNotComeBack() throws {
        let base = plan(usual)
        let runs = [run(0), run(3)]
        let swap = try #require(try detected(base, today: 3, runs: runs))
        let next = TrainerEngine.reorderWeek(base, draft: swap.draft, now: now)

        #expect(TrainerEngine.status(of: next.workouts[3], history: TrainerHistory(runs: runs), today: day(3), plan: next).status == .done)
        #expect(try detected(next, today: 3, runs: runs) == nil)
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(next))
        #expect(decoded.replacedDays == [day(3)])
    }

    @Test func longDoneADayEarlyLeavesTheEasyRunForSaturday() throws {
        let base = plan(usual)
        let runs = [run(0), run(1, .tempo), run(3, .intervals), run(4, .long, meters: 20_000)]
        let swap = try #require(try detected(base, today: 4, runs: runs))
        let next = TrainerEngine.reorderWeek(base, draft: swap.draft, now: now)

        #expect(swap.done?.kind == .long)
        #expect(swap.longMove == nil)
        #expect(kinds(next) == [.easy, .threshold, .easy, .vo2max, .long, .easy, .easy])
    }

    @Test func easyRunOnTheLongDayMovesTheLongToSunday() throws {
        let base = plan(usual)
        let swap = try #require(try detected(base, today: 5, runs: [run(0), run(1, .tempo), run(4), run(5)]))

        #expect(swap.replaced?.kind == .long)
        #expect(swap.target == day(6))
        #expect(TrainerEngine.reorderWeek(base, draft: swap.draft, now: now).postponedLongs == [day(5)])
    }

    @Test func hardWorkoutWithoutRoomStaysOutOfTheWeek() throws {
        let base = plan([.easy, .threshold, .easy, .easy, .vo2max, .easy, .long])
        let swap = try #require(try detected(base, today: 4, runs: [run(0), run(1, .tempo), run(4)]))

        #expect(swap.target == nil)
        #expect(swap.draft.tray.contains(.planned(day(4))))
        #expect(TrainerEngine.reorderWarnings(base, draft: swap.draft).isEmpty)
    }

    @Test func suggestionNeverJoinsHardDays() throws {
        for today in 1...5 {
            for kind in [RunKind.easy, .tempo, .intervals, .long] {
                let base = plan(usual)
                let runs = [run(0), run(today, kind, meters: kind == .long ? 20_000 : 10_000)]
                guard let swap = try detected(base, today: today, runs: runs) else { continue }
                #expect(TrainerEngine.reorderWarnings(base, draft: swap.draft).filter { $0.first >= day(today) }.isEmpty)
            }
        }
    }

    @Test func expectedRunSuggestsNothing() throws {
        let base = plan(usual)

        #expect(try detected(base, today: 3, runs: [run(0), run(3, .intervals)]) == nil)
        #expect(try detected(base, today: 4, runs: [run(4)]) == nil)
        #expect(try detected(base, today: 3, runs: [run(3)], kept: [day(3)]) == nil)
        #expect(try detected(base, today: 3, runs: [run(3, meters: 3_000)]) == nil)
        #expect(try detected(plan([.easy, .easy, .easy, .vo2max, .easy, .race, .off]), today: 3, runs: [run(3)]) == nil)
    }

    @Test func restDayRunTakesOnlyTheNextDaysRun() throws {
        let base = plan([.easy, .threshold, .easy, .off, .easy, .long, .off])
        let swap = try #require(try detected(base, today: 3, runs: [run(3)]))
        let next = TrainerEngine.reorderWeek(base, draft: swap.draft, now: now)

        #expect(kinds(next)[3...4] == [.easy, .off])
        #expect(try detected(plan([.easy, .off, .threshold, .easy, .easy, .long, .off]), today: 1, runs: [run(1)]) == nil)
    }

    @Test func extraRunFreesTheDayAndCanBeCorrectedLater() throws {
        let base = plan(usual)
        let runs = [run(0), run(3)]
        let history = TrainerHistory(runs: runs)
        let start = try draft(base, today: 3, runs: runs)
        let extra = try #require(TrainerEngine.doneSwap(
            base, draft: start, on: day(3), choice: .extra, history: history, today: day(3)
        ))
        let next = TrainerEngine.reorderWeek(base, draft: extra.draft, now: now)

        #expect(next.workouts[3].kind == .off)
        #expect(try detected(next, today: 3, runs: runs) == nil)

        let current = try draft(next, today: 3, runs: runs)
        let source = try #require(TrainerEngine.doneOptions(current).first { $0.workout.kind == .easy }).source
        let corrected = try #require(TrainerEngine.doneSwap(
            next, draft: current, on: day(3), choice: .workout(source), history: history, today: day(3)
        ))
        #expect(TrainerEngine.reorderWeek(next, draft: corrected.draft, now: now).workouts[3].kind == .easy)
    }

    @Test func choosingTheOriginalWorkoutAgainUndoesTheSwap() throws {
        let base = plan(usual)
        let runs = [run(0), run(3)]
        let history = TrainerHistory(runs: runs)
        let swap = try #require(try detected(base, today: 3, runs: runs))
        let next = TrainerEngine.reorderWeek(base, draft: swap.draft, now: now)
        let current = try draft(next, today: 3, runs: runs)
        let vo2 = try #require(TrainerEngine.doneOptions(current).first { $0.workout.kind == .vo2max })
        let back = try #require(TrainerEngine.doneSwap(next, draft: current, on: day(3), choice: .workout(vo2.source), history: history, today: day(3)))
        let result = TrainerEngine.reorderWeek(next, draft: back.draft, now: now)

        #expect(result.workouts[3].kind == .vo2max)
        #expect(result.workouts[4].kind == .easy)
    }

    @Test func missedWorkoutCanBeRecordedOnSunday() throws {
        let base = plan(usual)
        let runs = [run(0), run(1, .tempo), run(3, .intervals), run(5, .long, meters: 20_000), run(6)]
        let current = try draft(base, today: 6, runs: runs)
        let options = TrainerEngine.doneOptions(current)
        let first = try #require(options.first)
        let swap = try #require(TrainerEngine.doneSwap(
            base, draft: current, on: day(6), choice: .workout(first.source), history: TrainerHistory(runs: runs), today: day(6)
        ))

        #expect(options.map(\.workout.day) == [day(2), day(4)])
        #expect(TrainerEngine.reorderWeek(base, draft: swap.draft, now: now).workouts[2].kind == .off)
    }

    @Test func extraHardRunNeverCountsAsTheMovedWorkout() throws {
        let base = plan([.easy, .threshold, .easy, .easy, .easy, .long, .off])
        let runs = [run(0), run(1, .intervals)]
        let history = TrainerHistory(runs: runs)
        let start = try draft(base, today: 1, runs: runs)
        let extra = try #require(TrainerEngine.doneSwap(
            base, draft: start, on: day(1), choice: .extra, history: history, today: day(1)
        ))
        let next = TrainerEngine.reorderWeek(base, draft: extra.draft, now: now)
        let moved = try #require(next.workouts.first { $0.kind == .threshold })

        #expect(moved.day > day(1))
        #expect(TrainerEngine.status(of: moved, history: history, today: moved.day, plan: next).status == .today)
        #expect(TrainerEngine.hostedWorkout(on: day(1), plan: next, history: history, today: moved.day) == nil)
    }

    @Test func plannedWorkoutWithALongerEasyRunSuggestsNothing() throws {
        let evening = TrainerRun(activityId: 900, day: day(3), meters: 12_000, seconds: 3_600, kind: .easy)

        #expect(try detected(plan(usual), today: 3, runs: [run(0), run(3, .intervals, meters: 8_000), evening]) == nil)
    }

    @Test func offTargetQualityIsNotAnotherQuality() throws {
        var slow = run(3, .intervals)
        slow.blocksPaceSeconds = 262
        var base = plan(usual)
        base.workouts[3].steps = [TrainerStep(kind: .work, repeats: 5, meters: 1_000, paceLow: 225, paceHigh: 230)]

        #expect(try detected(base, today: 3, runs: [run(0), slow]) == nil)
    }

    @Test func easyLabelWithHardEffortSuggestsNothing() throws {
        var fast = run(1)
        fast.seconds = 2_700
        var zoned = run(1)
        zoned.zoneSeconds = [0, 900, 900, 700, 100]

        #expect(try detected(plan(usual), today: 1, runs: [run(0), fast]) == nil)
        #expect(try detected(plan(usual), today: 1, runs: [run(0), zoned]) == nil)
        #expect(try detected(plan(usual), today: 1, runs: [run(0), run(1)]) != nil)
    }
}
