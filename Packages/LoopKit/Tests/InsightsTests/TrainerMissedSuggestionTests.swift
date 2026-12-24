import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerMissedSuggestionTests {
    private let monday = Day(year: 2026, month: 12, day: 7)

    private func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private func workout(_ offset: Int, _ kind: TrainerDayKind) -> TrainerWorkout {
        TrainerWorkout(day: day(offset), kind: kind, title: kind.rawValue, totalMeters: kind == .off ? 0 : 10_000, steps: [], rationale: "")
    }

    private func plan(_ kinds: [TrainerDayKind], meters: Double? = 15_000, previous: [TrainerDayKind] = []) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Prova", date: day(90), distanceMeters: meters), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 60_000, longMeters: 18_000, thresholdFocus: "", vo2Focus: "")],
            workouts: previous.enumerated().map { workout($0.offset - 7, $0.element) } + kinds.enumerated().map { workout($0.offset, $0.element) },
            versions: []
        )
    }

    private let usual: [TrainerDayKind] = [.easy, .threshold, .easy, .vo2max, .optionalEasy, .long, .off]

    private func run(_ offset: Int, _ kind: RunKind = .easy) -> TrainerRun {
        TrainerRun(activityId: Int64(offset + 100), day: day(offset), meters: 10_000, seconds: 3_000, kind: kind)
    }

    private func suggestion(_ plan: TrainerPlan, today: Int, runs: [TrainerRun]) -> TrainerMissedSuggestion? {
        let draft = TrainerEngine.reorderDraft(plan, strength: nil, today: day(today), doneDays: Set(runs.map(\.day)), strengthDoneDays: [])!
        return TrainerEngine.missedSuggestion(plan, draft: draft, history: TrainerHistory(runs: runs), today: day(today))
    }

    @Test func missedThresholdTakesTheVO2DayForALongRace() throws {
        let fit = try #require(suggestion(plan(usual), today: 2, runs: [run(0)])?.fit)

        #expect(fit.workout.kind == .threshold)
        #expect(fit.target == day(3))
        #expect(fit.displaced?.kind == .vo2max)
        #expect(fit.reason == .race(meters: 15_000))
        #expect(fit.draft.workout(on: day(5))?.kind == .long)
        #expect(fit.draft.tray == [.planned(day(3))])
    }

    @Test func shortRaceKeepsTheVO2() throws {
        let result = try #require(suggestion(plan(usual, meters: 5_000), today: 2, runs: [run(0)]))

        #expect(result.missed.map(\.kind) == [.threshold])
        #expect(result.fit == nil)
    }

    @Test func workoutAlsoMissedLastWeekComesFirst() throws {
        let last = [run(-7), run(-4, .intervals), run(-2, .long)]
        let fit = try #require(suggestion(plan(usual, meters: 5_000, previous: usual), today: 2, runs: last + [run(0)])?.fit)

        #expect(fit.workout.kind == .threshold)
        #expect(fit.reason == .repeatedMiss)
    }

    @Test func freeSpaceKeepsBothQualities() throws {
        let fit = try #require(suggestion(plan([.easy, .threshold, .easy, .easy, .vo2max, .off, .long]), today: 2, runs: [run(0)])?.fit)

        #expect(fit.target == day(2))
        #expect(fit.reason == .replacesEasy)
        #expect(fit.draft.workout(on: day(4))?.kind == .vo2max)
    }

    @Test func missedLongGoesToTheFreeSunday() throws {
        let fit = try #require(suggestion(plan(usual), today: 6, runs: [run(0), run(1, .tempo), run(2), run(3, .intervals)])?.fit)

        #expect(fit.workout.kind == .long)
        #expect(fit.target == day(6))
        #expect(fit.reason == .freeDay)
    }

    @Test func hardRunYesterdayBlocksToday() {
        #expect(suggestion(plan(usual), today: 6, runs: [run(0), run(1, .tempo), run(3, .intervals), run(5, .race)]) == nil)
        let result = suggestion(
            plan([.easy, .long, .easy, .easy, .off, .off, .off]), today: 3, runs: [run(0), run(2, .intervals)]
        )
        #expect(result?.fit?.target != day(3))
    }

    @Test func missedVO2OnTheEveOfTheLongHasNoPlace() throws {
        let result = try #require(suggestion(plan(usual), today: 4, runs: [run(0), run(1, .tempo), run(2)]))

        #expect(result.missed.map(\.kind) == [.vo2max])
        #expect(result.fit == nil)
    }

    @Test func missedEasyRunSuggestsNothing() {
        #expect(suggestion(plan(usual), today: 1, runs: []) == nil)
    }

    @Test func raceWeekSuggestsNothing() {
        #expect(suggestion(plan([.easy, .threshold, .easy, .off, .off, .race, .off]), today: 2, runs: [run(0)]) == nil)
    }

    @Test func suggestionNeverAddsKilometers() throws {
        let base = plan(usual)
        let fit = try #require(suggestion(base, today: 2, runs: [run(0)])?.fit)
        let next = TrainerEngine.reorderWeek(base, draft: fit.draft, now: Date(timeIntervalSince1970: 1_800_000_000))

        #expect(next.workouts.map(\.totalMeters).reduce(0, +) <= base.workouts.map(\.totalMeters).reduce(0, +))
        #expect(TrainerEngine.reorderWarnings(base, draft: fit.draft).isEmpty)
    }
}
