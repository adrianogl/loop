import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerRecountedLongTests {
    private var saturday: Day { monday.adding(days: 5) }
    private var sunday: Day { monday.adding(days: 6) }
    private var nextMonday: Day { monday.adding(days: 7) }

    private func run(_ id: Int64, _ day: Day, _ meters: Double, _ kind: RunKind = .long) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: meters, seconds: meters / 1_000 * 335, kind: kind, pauses: 0)
    }

    private func history(_ runs: [TrainerRun]) -> TrainerHistory {
        var result = makeHistory()
        result.runs += runs
        return result
    }

    private func long(_ plan: TrainerPlan) throws -> TrainerWorkout {
        try #require(plan.workouts.first { $0.kind == .long && $0.day == saturday })
    }

    private func close(_ plan: TrainerPlan, _ history: TrainerHistory, today: Day, trigger: TrainerTrigger = .weekEnded(1)) -> TrainerPlan {
        TrainerEngine.adjust(plan, history: history, today: today, now: now, trigger: trigger)
    }

    @Test func aLongStoppedEarlyAndRepeatedOnSundayCountsByTheSecondOne() throws {
        let plan = makePlan()
        let planned = try long(plan)
        let stopped = run(901, saturday, 5_000)
        let full = run(902, sunday, planned.totalMeters)
        let history = history([stopped, full])

        let outcome = TrainerEngine.status(of: planned, history: history, today: nextMonday, plan: plan)
        #expect(outcome.status == .done)
        #expect(outcome.run?.activityId == 902)
        #expect(TrainerEngine.hostedWorkout(on: sunday, plan: plan, history: history, today: nextMonday)?.day == saturday)

        let closed = close(plan, history, today: nextMonday)
        #expect(closed.cappedLongs.isEmpty && closed.heldLongs.isEmpty)
    }

    @Test func aStoppedLongKeepsItsOwnRunWhenTheOtherOneIsShortToo() throws {
        let plan = makePlan()
        let planned = try long(plan)
        let history = history([run(901, saturday, 9_000), run(902, sunday, planned.totalMeters * 0.6)])
        let outcome = TrainerEngine.status(of: planned, history: history, today: nextMonday, plan: plan)
        #expect(outcome.status == .partial)
        #expect(outcome.run?.activityId == 901)
        #expect(TrainerEngine.hostedWorkout(on: sunday, plan: plan, history: history, today: nextMonday) == nil)
    }

    @Test func aMissedQualityTakesTheRunBeforeAStoppedOne() throws {
        let plan = makePlan()
        let strong = plan.workouts.filter { $0.day < nextMonday && ($0.kind == .threshold || $0.kind == .vo2max) }.sorted { $0.day < $1.day }
        try #require(strong.count == 2)
        let host = try #require(plan.workouts.first { $0.day < nextMonday && $0.day > strong[0].day && ($0.kind == .easy || $0.kind == .off || $0.kind == .optionalEasy) })
        let history = history([run(901, strong[0].day, 3_000, .tempo), run(902, host.day, 14_000, .tempo)])
        #expect(TrainerEngine.status(of: strong[0], history: history, today: nextMonday, plan: plan).status == .partial)
        #expect(TrainerEngine.matchedRun(for: strong[1], plan: plan, history: history, today: nextMonday)?.activityId == 902)
    }

    @Test(arguments: [false, true]) func theLongFinishedAfterTheClosingRemovesTheCap(otherDay: Bool) throws {
        let plan = makePlan()
        let planned = try long(plan)
        let first = run(901, saturday, planned.totalMeters * 0.6)
        let second = otherDay ? run(902, sunday, planned.totalMeters) : run(902, saturday, planned.totalMeters * 0.4)
        let closed = close(plan, history([first]), today: saturday)
        try #require(!closed.cappedLongs.isEmpty)

        let full = history([first, second])
        #expect(TrainerEngine.pendingTriggers(closed, history: full, today: sunday).contains(.weekRevisited(1)))
        let revisited = close(closed, full, today: sunday, trigger: .weekRevisited(1))

        #expect(revisited.cappedLongs.isEmpty && revisited.heldLongs.isEmpty)
        #expect(revisited.versions.last?.summary.contains("recontado") == true)
        #expect(revisited.weeks[1].longMeters > closed.weeks[1].longMeters || closed.weeks[1].longMeters == plan.weeks[1].longMeters)
        #expect(TrainerEngine.pendingTriggers(revisited, history: full, today: sunday).isEmpty)
    }

    @Test func theLongInBlocksIsNotCountedTwice() throws {
        let continuous = makePlan()
        let plan = TrainerEngine.adjust(continuous, history: makeHistory(), today: monday, now: now, trigger: .longModeChanged)
        let planned = try long(plan)
        let first = run(901, saturday, planned.totalMeters * 0.6)
        let second = run(902, saturday, planned.totalMeters * 0.4)
        let closed = close(plan, history([first]), today: saturday)
        #expect(closed.longStageMisses == plan.longStageMisses + 1)

        let full = history([first, second])
        let revisited = close(closed, full, today: sunday, trigger: .weekRevisited(1))
        let once = close(plan, full, today: sunday)
        #expect(revisited.longStageMisses == once.longStageMisses)
        #expect(revisited.longStage == once.longStage)
    }

    @Test func aCapChangedByAnotherLongModeIsNotRestored() throws {
        let plan = makePlan()
        let planned = try long(plan)
        let first = run(901, saturday, planned.totalMeters * 0.6)
        let closed = close(plan, history([first]), today: saturday)
        let changed = TrainerEngine.adjust(closed, history: history([first]), today: saturday, now: now, trigger: .longModeChanged)
        let revisited = close(changed, history([first, run(902, saturday, planned.totalMeters * 0.4)]), today: sunday, trigger: .weekRevisited(1))
        #expect(revisited.longMode == .blocks)
        #expect(revisited.longStage == changed.longStage)
    }
}
