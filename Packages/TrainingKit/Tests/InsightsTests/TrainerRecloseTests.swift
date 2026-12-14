import Foundation
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerRecloseTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func run(_ id: Int64, _ day: Day, km: Double, pace: Double = 335, kind: RunKind, pauses: Int? = 0, excludeRests: Bool = false) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * pace, kind: kind, pauses: pauses, pausesExcludeRests: excludeRests)
    }

    private func baseRuns() -> [TrainerRun] {
        (1...4).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            return [
                run(base + 1, start, km: 8, pace: 340, kind: .easy),
                run(base + 3, start.adding(days: 2), km: 8, pace: 340, kind: .easy),
                run(base + 4, start.adding(days: 5), km: Double(18 - week), kind: .long),
            ]
        }
    }

    private func plan() -> TrainerPlan {
        let target = TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
        return TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [],
            history: TrainerHistory(runs: baseRuns(), readiness: [:], predictions: [10_000: 2_580]), today: monday, now: now, startMeters: 70_000
        )
    }

    private func weekRuns(_ plan: TrainerPlan, start: Day, longPauses: Int, excludeRests: Bool) -> [TrainerRun] {
        plan.workouts
            .filter { $0.day >= start && $0.day < start.adding(days: 7) && $0.totalMeters > 0 && $0.kind != .optionalEasy }
            .enumerated()
            .map { offset, workout in
                run(Int64(1_000 + monday.days(until: start) * 10 + offset), workout.day, km: workout.totalMeters / 1_000, pace: 300,
                    kind: workout.kind == .long ? .long : .easy, pauses: workout.kind == .long ? longPauses : 0, excludeRests: excludeRests)
            }
    }

    private func history(_ plan: TrainerPlan, longPauses: Int, excludeRests: Bool, start: Day? = nil, previous: [TrainerRun] = []) -> TrainerHistory {
        let runs = weekRuns(plan, start: start ?? monday, longPauses: longPauses, excludeRests: excludeRests)
        return TrainerHistory(runs: baseRuns() + previous + runs, readiness: [:], predictions: [10_000: 2_580])
    }

    private func closedAfterTwoPausedLongs() -> (first: TrainerPlan, closed: TrainerPlan, previous: [TrainerRun], sunday: Day) {
        let original = plan()
        let firstWeek = weekRuns(original, start: monday, longPauses: 2, excludeRests: true)
        let first = TrainerEngine.adjust(
            original, history: history(original, longPauses: 2, excludeRests: true), today: monday.adding(days: 6), now: now, trigger: .weekEnded(1)
        )
        let secondMonday = monday.adding(days: 7)
        let sunday = secondMonday.adding(days: 6)
        let paused = history(first, longPauses: 2, excludeRests: true, start: secondMonday, previous: firstWeek)
        let closed = TrainerEngine.adjust(first, history: paused, today: sunday, now: now, trigger: .weekEnded(2))
        return (first, closed, firstWeek, sunday)
    }

    @Test func recloseUndoesTheHoldOfAWrongPauseAndKeepsTheSnapshot() throws {
        let (first, closed, previous, sunday) = closedAfterTwoPausedLongs()
        let secondMonday = monday.adding(days: 7)
        #expect(first.heldLongs.isEmpty)
        #expect(closed.heldLongs[first.weeks[2].start] != nil)
        #expect(closed.versions.last?.closing == TrainerClosingState(first))

        let fixed = history(first, longPauses: 0, excludeRests: true, start: secondMonday, previous: previous)
        let week = try #require(TrainerEngine.reclosableWeek(closed, today: sunday))
        #expect(week.index == 2)
        let reclosed = try #require(TrainerEngine.reclose(closed, history: fixed, today: sunday, now: now))

        #expect(reclosed.heldLongs.isEmpty)
        #expect(reclosed.versions.count == closed.versions.count + 1)
        #expect(reclosed.versions.last?.trigger == .weekEnded(2))
        #expect(reclosed.versions.last?.summary.hasPrefix("Fechamento da semana 2 refeito.") == true)
        #expect(reclosed.versions.last?.closing == TrainerClosingState(first))
        let reasons = reclosed.versions.last?.changes.map(\.reason) ?? []
        #expect(!reasons.contains(TrainerEngineText.skeletonFallback))
        #expect(reasons.contains { $0.hasPrefix("O longão de 21/11 não teve pausas além das planejadas.") })
    }

    @Test func recloseOfAnIsolatedPauseHasNoHoldToUndo() throws {
        let original = plan()
        let sunday = monday.adding(days: 6)
        let closed = TrainerEngine.adjust(original, history: history(original, longPauses: 2, excludeRests: true), today: sunday, now: now, trigger: .weekEnded(1))
        #expect(closed.heldLongs.isEmpty)

        let reclosed = try #require(TrainerEngine.reclose(closed, history: history(original, longPauses: 0, excludeRests: true), today: sunday, now: now))

        #expect(reclosed.heldLongs.isEmpty)
        #expect(reclosed.weeks[1].targetMeters == closed.weeks[1].targetMeters)
    }

    @Test func keptDaysStayAsTheyWereAndTheRestOfTheReclosingApplies() throws {
        let original = plan()
        let sunday = monday.adding(days: 6)
        let closed = TrainerEngine.adjust(original, history: history(original, longPauses: 2, excludeRests: true), today: sunday, now: now, trigger: .weekEnded(1))
        let fixed = history(original, longPauses: 0, excludeRests: true)
        let full = try #require(TrainerEngine.reclose(closed, history: fixed, today: sunday, now: now))
        let changedDays = full.workouts.filter { new in closed.workouts.first { $0.day == new.day } != new }.map(\.day)
        let kept = try #require(changedDays.first)

        let reclosed = try #require(TrainerEngine.reclose(closed, history: fixed, today: sunday, now: now, keeping: [kept]))

        let before = try #require(closed.workouts.first { $0.day == kept })
        let after = try #require(reclosed.workouts.first { $0.day == kept })
        #expect(after.title == before.title && after.totalMeters == before.totalMeters && after.edited)
        #expect(reclosed.workouts.filter { $0.day == kept }.count == 1)
        #expect(reclosed.workouts.map(\.day) == reclosed.workouts.map(\.day).sorted())
        #expect(reclosed.versions.last?.changes.contains { $0.day == kept } == false)
        #expect(reclosed.heldLongs.isEmpty)
        for day in changedDays.dropFirst() {
            #expect(reclosed.workouts.first { $0.day == day } == full.workouts.first { $0.day == day })
        }
    }

    @Test func oldReclosingKeepsALongRunOnAnotherDayProcessed() throws {
        var original = plan()
        original.longMode = .blocks
        let sunday = monday.adding(days: 6)
        let moved = history(original, longPauses: 0, excludeRests: true)
        let runs = moved.runs.map { run in
            run.kind == .long && run.day >= monday
                ? TrainerRun(activityId: run.activityId, day: sunday, meters: run.meters, seconds: run.seconds, kind: .long, pauses: 0, pausesExcludeRests: true)
                : run
        }
        let longOnSunday = TrainerHistory(runs: runs, readiness: [:], predictions: [10_000: 2_580])
        var closed = TrainerEngine.adjust(original, history: longOnSunday, today: sunday, now: now, trigger: .weekEnded(1))
        closed.versions[closed.versions.count - 1].closing = nil
        closed.heldLongs[original.weeks[1].start] = 15_000

        let reclosed = try #require(TrainerEngine.reclose(closed, history: longOnSunday, today: sunday, now: now))

        #expect(closed.longStageStreak > 0)
        #expect(reclosed.longStage == closed.longStage)
        #expect(reclosed.longStageStreak == closed.longStageStreak)
        #expect(reclosed.longStageMisses == closed.longStageMisses)
    }

    @Test func recloseWithoutSnapshotDropsTheHoldOfTheNextWeek() throws {
        var (first, closed, previous, sunday) = closedAfterTwoPausedLongs()
        closed.versions[closed.versions.count - 1].closing = nil
        #expect(closed.heldLongs[first.weeks[2].start] != nil)

        let fixed = history(first, longPauses: 0, excludeRests: true, start: monday.adding(days: 7), previous: previous)
        let reclosed = try #require(TrainerEngine.reclose(closed, history: fixed, today: sunday, now: now))

        #expect(reclosed.heldLongs.isEmpty)
        #expect(reclosed.versions.last?.changes.contains { $0.reason == TrainerEngineText.skeletonFallback } == false)
    }

    @Test func onlyTheLastClosedWeekUntilTheEndOfTheNextWeek() {
        let original = plan()
        #expect(TrainerEngine.reclosableWeek(original, today: monday) == nil)
        let closed = TrainerEngine.adjust(original, history: history(original, longPauses: 0, excludeRests: true), today: monday.adding(days: 6), now: now, trigger: .weekEnded(1))
        #expect(TrainerEngine.reclosableWeek(closed, today: monday.adding(days: 13))?.index == 1)
        #expect(TrainerEngine.reclosableWeek(closed, today: monday.adding(days: 14)) == nil)
        var ended = closed
        ended.endedOn = monday.adding(days: 8)
        #expect(TrainerEngine.reclosableWeek(ended, today: monday.adding(days: 8)) == nil)
    }

    @Test func anotherChangeAfterTheCloseBlocksTheReclose() {
        let original = plan()
        let sunday = monday.adding(days: 6)
        let closed = TrainerEngine.adjust(original, history: history(original, longPauses: 0, excludeRests: true), today: sunday, now: now, trigger: .weekEnded(1))
        let fatigue = TrainerEngine.adjust(
            closed, history: history(original, longPauses: 0, excludeRests: true), today: sunday.adding(days: 2), now: now,
            trigger: .request(TrainerRequest(category: .fatigue, text: "cansado", from: sunday.adding(days: 2)))
        )
        #expect(TrainerEngine.reclosableWeek(fatigue, today: sunday.adding(days: 2)) == nil)
        var revisited = closed
        revisited.versions.append(TrainerVersion(number: 99, createdAt: now, trigger: .weekRevisited(1), summary: "", changes: []))
        revisited.versions.append(TrainerVersion(number: 100, createdAt: now, trigger: .strengthChanged, summary: "", changes: []))
        #expect(TrainerEngine.reclosableWeek(revisited, today: sunday.adding(days: 2))?.index == 1)
    }

    @Test func aRulesRefreshOrALaterLightWeekKeepsTheReclose() {
        let original = plan()
        let sunday = monday.adding(days: 6)
        let closed = TrainerEngine.adjust(original, history: history(original, longPauses: 0, excludeRests: true), today: sunday, now: now, trigger: .weekEnded(1))
        var changed = closed
        changed.versions.append(TrainerVersion(number: 98, createdAt: now, trigger: .lightWeek(monday.adding(days: 14)), summary: "", changes: []))
        changed.versions.append(TrainerVersion(
            number: 99, createdAt: now, trigger: .request(TrainerRequest(category: .other, text: "", from: sunday)), summary: "", changes: []
        ))
        #expect(TrainerEngine.reclosableWeek(changed, today: sunday.adding(days: 1))?.index == 1)
        var nextWeek = closed
        nextWeek.versions.append(TrainerVersion(number: 98, createdAt: now, trigger: .lightWeek(monday.adding(days: 7)), summary: "", changes: []))
        #expect(TrainerEngine.reclosableWeek(nextWeek, today: sunday.adding(days: 1)) == nil)
        var closedWeek = closed
        closedWeek.versions.append(TrainerVersion(number: 98, createdAt: now, trigger: .lightWeek(monday), summary: "", changes: []))
        #expect(TrainerEngine.reclosableWeek(closedWeek, today: sunday) == nil)
    }

    @Test func closingStateSurvivesTheVersionJson() throws {
        var original = plan()
        original.heldLongs = [monday.adding(days: 7): 15_000]
        original.calmWeeks = [monday.adding(days: 14)]
        let version = TrainerVersion(number: 2, createdAt: now, trigger: .weekEnded(1), summary: "", changes: [], closing: TrainerClosingState(original))
        let decoded = try JSONDecoder().decode(TrainerVersion.self, from: JSONEncoder().encode(version))
        #expect(decoded == version)
        let legacy = try JSONDecoder().decode(
            TrainerVersion.self, from: JSONEncoder().encode(TrainerVersion(number: 1, createdAt: now, trigger: .created, summary: "", changes: []))
        )
        #expect(legacy.closing == nil)
    }
}
