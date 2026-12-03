import Foundation
import Testing
import TrainingCore
@testable import Insights

@Suite struct TrainerWorkoutMoveTests {
    private let monday = Day(year: 2026, month: 11, day: 30)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var wednesday: Day { monday.adding(days: 2) }
    private var thursday: Day { monday.adding(days: 3) }
    private var friday: Day { monday.adding(days: 4) }
    private var saturday: Day { monday.adding(days: 5) }
    private var sunday: Day { monday.adding(days: 6) }

    private func workout(_ offset: Int, _ kind: TrainerDayKind, meters: Double = 9_000, method: TrainerMethod? = nil) -> TrainerWorkout {
        TrainerWorkout(
            day: monday.adding(days: offset), kind: kind, title: "\(kind.rawValue) \(offset)", totalMeters: kind == .off ? 0 : meters,
            steps: [], rationale: "", method: method
        )
    }

    private func plan(friday fridayKind: TrainerDayKind = .easy) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230), weeks: [],
            workouts: [
                workout(0, .off), workout(1, .threshold, method: .cruiseIntervals), workout(2, .easy), workout(3, .vo2max, method: .intervals),
                workout(4, fridayKind), workout(5, .long, meters: 20_000), workout(6, .off), workout(7, .easy),
            ],
            versions: []
        )
    }

    private func kind(_ plan: TrainerPlan, _ day: Day) -> TrainerDayKind? {
        plan.workouts.first { $0.day == day }?.kind
    }

    @Test func missedWorkoutOfTheWeekCanMoveToARestDayUntilSunday() {
        let targets = TrainerEngine.moveTargets(plan(), from: wednesday, today: thursday, doneDays: [])

        #expect(targets.map(\.day) == [thursday, friday, saturday, sunday])
        #expect(targets.filter(\.available).map(\.day) == [sunday])
    }

    @Test func optionalEasyIsAlsoATarget() {
        let targets = TrainerEngine.moveTargets(plan(friday: .optionalEasy), from: wednesday, today: thursday, doneDays: [])

        #expect(targets.filter(\.available).map(\.day) == [friday, sunday])
    }

    @Test func futureWorkoutOnlyMovesForward() {
        let targets = TrainerEngine.moveTargets(plan(friday: .easy), from: friday, today: monday, doneDays: [])

        #expect(targets.map(\.day) == [saturday, sunday])
    }

    @Test func doneLongRaceSundayAndLastWeekAreNotMovable() {
        #expect(TrainerEngine.movableWorkout(plan(), day: wednesday, today: thursday, doneDays: [wednesday]) == nil)
        #expect(TrainerEngine.movableWorkout(plan(), day: saturday, today: thursday, doneDays: []) == nil)
        #expect(TrainerEngine.movableWorkout(plan(), day: sunday, today: thursday, doneDays: []) == nil)
        #expect(TrainerEngine.movableWorkout(plan(), day: wednesday, today: monday.adding(days: 7), doneDays: []) == nil)
        #expect(TrainerEngine.movableWorkout(plan(), day: wednesday, today: thursday, doneDays: [])?.kind == .easy)
    }

    @Test func movingSwapsWithTheRestDayAndKeepsTheMark() {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)

        #expect(kind(moved, wednesday) == .off)
        #expect(kind(moved, sunday) == .easy)
        #expect(moved.movedWorkouts == [TrainerWorkoutMove(from: wednesday, to: sunday, kind: .easy)])
        #expect(TrainerEngine.move(moved, involving: wednesday)?.to == sunday)
        #expect(TrainerEngine.move(moved, involving: sunday)?.from == wednesday)
        #expect(moved.versions.last?.summary.contains("adiado para") == true)
    }

    @Test func takenSundayIsNoLongerATargetAndBlocksPostponingTheLong() {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)

        let targets = TrainerEngine.moveTargets(moved, from: friday, today: thursday, doneDays: [])
        #expect(targets.filter(\.available).isEmpty)
        #expect(TrainerEngine.postponableLong(moved, week: monday, today: thursday, doneDays: []) == nil)
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: thursday, doneDays: []) != nil)
    }

    @Test func movedWorkoutCannotMoveAgainUntilUndone() {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)

        #expect(TrainerEngine.movableWorkout(moved, day: sunday, today: thursday, doneDays: []) == nil)
        #expect(TrainerEngine.movableWorkout(moved, day: wednesday, today: thursday, doneDays: []) == nil)
    }

    @Test func undoPutsTheWorkoutBackAndDropsTheMark() {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)
        let move = TrainerEngine.undoableMove(moved, day: sunday, doneDays: [])

        #expect(move != nil)
        let undone = TrainerEngine.undoMove(moved, move!, now: now)
        #expect(kind(undone, wednesday) == .easy)
        #expect(kind(undone, sunday) == .off)
        #expect(undone.movedWorkouts.isEmpty)
        #expect(TrainerEngine.undoableMove(moved, day: sunday, doneDays: [sunday]) == nil)
    }

    @Test func markWithoutTheWorkoutOnTheTargetIsIgnored() {
        var orphan = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)
        orphan = TrainerEngine.swapWorkouts(orphan, wednesday, sunday, now: now)

        #expect(TrainerEngine.activeMoves(orphan).isEmpty)
        #expect(TrainerEngine.movableWorkout(orphan, day: wednesday, today: thursday, doneDays: [])?.kind == .easy)
    }

    @Test func missedDayStopsCountingAsMissedAfterTheMove() {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)
        let origin = moved.workouts.first { $0.day == wednesday }!
        let history = TrainerHistory(runs: [])

        #expect(TrainerEngine.status(of: origin, history: history, today: thursday).status == .skipped)
    }

    @Test func qualityMovedToTheDayAfterTheLongWarns() {
        let warning = TrainerEngine.moveWarning(plan(), from: thursday, to: sunday, candidates: [sunday])

        #expect(warning?.title.contains("logo depois do longão") == true)
        #expect(TrainerEngine.moveWarning(plan(), from: wednesday, to: sunday, candidates: [sunday]) == nil)
    }

    @Test func movesSurviveEncoding() throws {
        let moved = TrainerEngine.moveWorkout(plan(), from: wednesday, to: sunday, now: now)
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(moved))

        #expect(decoded.movedWorkouts == moved.movedWorkouts)
    }

    @Test func saturdayFreedByThePostponedLongTakesTheMissedWorkout() {
        let postponed = TrainerEngine.postponeLong(plan(), TrainerLongPostpone(from: saturday, to: sunday), now: now)
        let targets = TrainerEngine.moveTargets(postponed, from: wednesday, today: thursday, doneDays: [])

        #expect(targets.filter(\.available).map(\.day) == [saturday])
        #expect(TrainerEngine.restorableLong(postponed, week: monday, today: thursday, doneDays: []) != nil)

        let moved = TrainerEngine.moveWorkout(postponed, from: wednesday, to: saturday, now: now)
        #expect(kind(moved, saturday) == .easy)
        #expect(kind(moved, sunday) == .long)
        #expect(TrainerEngine.longPostpone(moved, week: monday) != nil)
        #expect(TrainerEngine.move(moved, involving: saturday)?.from == wednesday)
        #expect(TrainerEngine.restorableLong(moved, week: monday, today: thursday, doneDays: []) == nil)
    }
}
