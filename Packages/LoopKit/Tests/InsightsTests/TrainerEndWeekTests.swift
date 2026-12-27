import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerEndWeekTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var sunday: Day { monday.adding(days: 6) }

    private func run(_ id: Int64, _ day: Day, km: Double, kind: RunKind = .easy) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * 330, kind: kind, pauses: 0)
    }

    private func base() -> [TrainerRun] {
        (1...6).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            return (0..<4).map { run(Int64(week * 10 + $0), start.adding(days: $0), km: 11) } + [run(Int64(week * 10 + 5), start.adding(days: 6), km: 17, kind: .long)]
        }
    }

    private func plan(longDay: Int = 7) -> TrainerPlan {
        let structure: [Int: TrainerDayKind] = longDay == 7
            ? [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .off, 6: .easy, 7: .long]
            : [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .off, 6: .long, 7: .easy]
        return TrainerEngine.create(
            target: TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 12 * 7 + 6), distanceMeters: 21_097.5, goalSeconds: 5_700),
            structure: structure, strength: [], history: TrainerHistory(runs: base()), today: monday, now: now, startMeters: 60_000
        )
    }

    private func history(_ plan: TrainerPlan, before day: Day, extra: [TrainerRun] = []) -> TrainerHistory {
        let done = plan.workouts.filter { $0.day >= monday && $0.day < day && $0.totalMeters > 0 }.enumerated().map { offset, workout in
            run(Int64(1_000 + offset), workout.day, km: workout.totalMeters / 1_000, kind: workout.kind == .long ? .long : .easy)
        }
        return TrainerHistory(runs: base() + done + extra)
    }

    private func long(_ plan: TrainerPlan, from start: Day) throws -> TrainerWorkout {
        try #require(plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == start })
    }

    @Test func appearsFromFridayWhileTheWeekIsOpen() throws {
        let plan = plan()
        let history = history(plan, before: monday.adding(days: 3))
        #expect(TrainerEngine.endableWeek(plan, history: history, today: monday.adding(days: 3)) == nil)
        #expect(TrainerEngine.endableWeek(plan, history: history, today: monday.adding(days: 4))?.index == 1)
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: sunday, now: now))
        #expect(TrainerEngine.endableWeek(ended, history: history, today: sunday) == nil)
    }

    @Test func missedLongIsCountedAtTheClosingAndRepeats() throws {
        let plan = plan()
        let history = history(plan, before: sunday)
        let missed = try long(plan, from: monday)
        #expect(TrainerEngine.openWorkouts(plan, week: plan.weeks[0], history: history, today: sunday) == [missed])
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: sunday, now: now))
        #expect(ended.isEndedByHand(week: monday))
        #expect(ended.skippedLongs[missed.day] != nil)
        #expect(ended.fatigueWeeks.isEmpty)
        #expect(try long(ended, from: monday.adding(days: 7)).totalMeters <= missed.totalMeters)
        #expect(ended.versions.last?.summary.contains("não foi feito") == true)

        let nextMonday = monday.adding(days: 7)
        #expect(!TrainerEngine.pendingTriggers(ended, history: history, today: nextMonday).contains(.weekRevisited(1)))
        let automatic = TrainerEngine.adjust(plan, history: history, today: sunday, now: now, trigger: .weekEnded(1))
        #expect(automatic.skippedLongs.isEmpty)
        #expect(!automatic.isEndedByHand(week: monday))
    }

    @Test func missedWorkoutsOfTheEndedWeekAreNotDone() throws {
        let plan = plan(longDay: 6)
        let friday = monday.adding(days: 4)
        let history = history(plan, before: friday)
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: friday, now: now))
        let open = TrainerEngine.openWorkouts(plan, week: plan.weeks[0], history: history, today: friday)
        #expect(open.map(\.day) == [friday.adding(days: 1), friday.adding(days: 2)])
        for workout in open {
            #expect(TrainerEngine.status(of: workout, history: history, today: friday, plan: ended).status == .missed)
            #expect(TrainerEngine.status(of: workout, history: history, today: friday, plan: plan).status == .planned)
        }
        #expect(ended.skippedLongs[friday.adding(days: 1)] != nil)
    }

    @Test func missedEasyRunKeepsTheNextWeek() throws {
        let plan = plan(longDay: 6)
        let history = history(plan, before: sunday)
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: sunday, now: now))
        let automatic = TrainerEngine.adjust(plan, history: history, today: sunday, now: now, trigger: .weekEnded(1))
        #expect(ended.workouts == automatic.workouts)
        #expect(ended.skippedLongs.isEmpty)
    }

    @Test func runAfterEndingRestoresTheLongOnReclose() throws {
        let plan = plan()
        let before = history(plan, before: sunday)
        let ended = try #require(TrainerEngine.endWeek(plan, history: before, today: sunday, now: now))
        let missed = try long(plan, from: monday)
        let after = history(plan, before: sunday, extra: [run(9_000, sunday, km: missed.totalMeters / 1_000, kind: .long)])
        #expect(TrainerEngine.status(of: missed, history: after, today: sunday, plan: ended).status == .done)
        #expect(TrainerEngine.hasRunsAfterClosing(ended, week: ended.weeks[0], history: after))
        let reclosed = try #require(TrainerEngine.reclose(ended, history: after, today: sunday, now: now))
        #expect(reclosed.skippedLongs.isEmpty)

        let other = history(plan, before: sunday, extra: [run(9_001, sunday, km: 5)])
        let short = try #require(TrainerEngine.reclose(ended, history: other, today: sunday, now: now))
        #expect(short.isEndedByHand(week: monday))
    }

    @Test func shortLongBeforeItsDayClosesAsTheAutomaticClosing() throws {
        let plan = plan(longDay: 6)
        let friday = monday.adding(days: 4)
        let planned = try long(plan, from: monday)
        let history = history(plan, before: friday, extra: [run(9_000, friday, km: 9, kind: .long)])
        #expect(TrainerEngine.openWorkouts(plan, week: plan.weeks[0], history: history, today: friday).map(\.day) == [sunday])
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: friday, now: now))
        let automatic = TrainerEngine.adjust(plan, history: history, today: friday.adding(days: 1), now: now, trigger: .weekEnded(1))
        let next = monday.adding(days: 7)
        #expect(try long(ended, from: next).totalMeters == long(automatic, from: next).totalMeters)
        #expect(try long(ended, from: next).totalMeters <= planned.totalMeters)
        #expect(ended.versions.last?.summary == automatic.versions.last?.summary)
        #expect(ended.skippedLongs.isEmpty)
        #expect(TrainerEngine.status(of: planned, history: history, today: friday, plan: ended).status == .partial)
    }

    @Test func wholeLongBeforeItsDayIsNotMissed() throws {
        let plan = plan(longDay: 6)
        let friday = monday.adding(days: 4)
        let planned = try long(plan, from: monday)
        let history = history(plan, before: friday, extra: [run(9_000, friday, km: planned.totalMeters / 1_000, kind: .long)])
        #expect(TrainerEngine.openWorkouts(plan, week: plan.weeks[0], history: history, today: friday).map(\.day) == [sunday])
        let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: friday, now: now))
        let automatic = TrainerEngine.adjust(plan, history: history, today: friday.adding(days: 1), now: now, trigger: .weekEnded(1))
        let next = monday.adding(days: 7)
        #expect(try long(ended, from: next).totalMeters == long(automatic, from: next).totalMeters)
        #expect(ended.skippedLongs.isEmpty)
        #expect(TrainerEngine.status(of: planned, history: history, today: friday, plan: ended).status == .done)
        #expect(TrainerEngine.hostedWorkout(on: friday, plan: ended, history: history, today: friday)?.day == planned.day)
    }

    @Test func postponedLongRunAfterEndingCountsAsWithoutPostponing() throws {
        let plan = plan(longDay: 6)
        let friday = monday.adding(days: 4)
        let before = history(plan, before: friday)
        let ended = try #require(TrainerEngine.endWeek(plan, history: before, today: friday, now: now))
        let missed = try long(plan, from: monday)
        #expect(ended.skippedLongs[missed.day] != nil)
        let postpone = try #require(TrainerEngine.postponableLong(ended, week: monday, today: friday, doneDays: []))
        let postponed = TrainerEngine.postponeLong(ended, postpone, now: now)
        #expect(postponed.skippedLongs[missed.day] != nil)
        #expect(!TrainerEngine.pendingTriggers(postponed, history: before, today: sunday.adding(days: 1)).contains(.weekRevisited(1)))

        let after = history(plan, before: friday, extra: [run(9_000, sunday, km: missed.totalMeters / 1_000, kind: .long)])
        func revisited(_ plan: TrainerPlan) -> TrainerPlan {
            TrainerEngine.pendingTriggers(plan, history: after, today: sunday).reduce(plan) {
                TrainerEngine.adjust($0, history: after, today: sunday, now: now, trigger: $1)
            }
        }
        let next = monday.adding(days: 7)
        let direct = revisited(ended)
        let moved = revisited(postponed)
        #expect(direct.skippedLongs.isEmpty)
        #expect(moved.skippedLongs.isEmpty)
        #expect(try long(moved, from: next).totalMeters == long(direct, from: next).totalMeters)
        #expect(try long(moved, from: next).totalMeters > long(ended, from: next).totalMeters)

        #expect(TrainerEngine.reclosableWeek(postponed, today: sunday)?.index == 1)
        let reclosed = try #require(TrainerEngine.reclose(postponed, history: after, today: sunday, now: now))
        #expect(reclosed.skippedLongs.isEmpty)
        #expect(try long(reclosed, from: next).totalMeters == long(direct, from: next).totalMeters)
    }

    @Test(arguments: [WeekStart.monday, .sunday]) func longOnTheFirstDayOfTheNextShownWeekIsNotGivenUp(first: WeekStart) throws {
        try WeekStart.$scoped.withValue(first) {
            let plan = plan()
            let friday = monday.adding(days: 4)
            let history = history(plan, before: friday)
            let planned = try long(plan, from: monday)
            #expect(planned.day == sunday)
            let ended = try #require(TrainerEngine.endWeek(plan, history: history, today: friday, now: now))
            let open = TrainerEngine.openWorkouts(plan, week: plan.weeks[0], history: history, today: friday)
            let status = TrainerEngine.status(of: planned, history: history, today: friday, plan: ended).status
            let next = monday.adding(days: 7)
            if first == .monday {
                #expect(open.contains(planned))
                #expect(status == .missed)
                #expect(ended.skippedLongs[sunday] != nil)
            } else {
                #expect(open.map(\.day) == [friday.adding(days: 1)])
                #expect(status == .planned)
                #expect(ended.skippedLongs.isEmpty)
                #expect(TrainerEngine.pendingTriggers(ended, history: history, today: next).contains(.weekRevisited(1)))
            }
        }
    }

    @Test func raceAheadKeepsTheWeekOpen() {
        var plan = plan()
        plan.workouts = plan.workouts.map { workout in
            var workout = workout
            if workout.day == sunday { workout.kind = .race }
            return workout
        }
        #expect(TrainerEngine.endableWeek(plan, history: history(plan, before: sunday), today: sunday.adding(days: -1)) == nil)
    }

    @Test func loweringTheVolumeLowersTheTaper() throws {
        var plan = plan()
        plan.peakMeters = 72_000
        let today = monday.adding(days: 49)
        let edited = TrainerEngine.adjust(
            plan, history: history(plan, before: monday), today: today, now: now, trigger: .edited(TrainerEdit(startMeters: 38_000, peakMeters: 72_000))
        )
        let normal = try #require(edited.weeks.last { $0.phase != .taper && !$0.isRecovery })
        let taper = edited.weeks.filter { $0.phase == .taper }
        #expect(!taper.isEmpty)
        #expect(taper.allSatisfy { $0.targetMeters <= normal.targetMeters * 0.75 && $0.longMeters <= normal.longMeters })
    }

    @Test func markSurvivesTheSavedPlan() throws {
        let plan = plan()
        let ended = try #require(TrainerEngine.endWeek(plan, history: history(plan, before: sunday), today: sunday, now: now))
        let copy = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(ended))
        #expect(copy.isEndedByHand(week: monday))
    }
}
