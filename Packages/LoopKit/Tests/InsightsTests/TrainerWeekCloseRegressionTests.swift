import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerWeekCloseRegressionTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var raceDay: Day { monday.adding(days: 12 * 7 + 5) }
    private var half: TrainerTarget {
        TrainerTarget(kind: .race, name: "Meia", date: raceDay, distanceMeters: 21_097.5, goalSeconds: 5_700)
    }

    private func run(
        _ id: Int64, _ day: Day, km: Double, pace: Double = 335, kind: RunKind, pauses: Int? = 0, fade: Int? = nil,
        onTarget: Int? = nil, total: Int? = nil
    ) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * pace, kind: kind, fadeKm: fade, pauses: pauses, activeOnTarget: onTarget, activeTotal: total)
    }

    private func baseHistory(extra: [TrainerRun] = []) -> TrainerHistory {
        var runs: [TrainerRun] = []
        for week in 1...4 {
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            runs.append(run(base + 1, start, km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 2, start.adding(days: 1), km: 10, pace: 262, kind: .tempo, onTarget: 3, total: 3))
            runs.append(run(base + 3, start.adding(days: 2), km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 4, start.adding(days: 5), km: Double(18 - week), kind: .long))
        }
        return TrainerHistory(runs: runs + extra, readiness: [:], predictions: [10_000: 2_580, 5_000: 1_230])
    }

    private func plan(longMode: TrainerLongMode = .continuous) -> TrainerPlan {
        TrainerEngine.create(
            target: half, structure: TrainerEngine.defaultStructure, strength: [], history: baseHistory(), today: monday, now: now,
            startMeters: 70_000, longMode: longMode
        )
    }

    private func weekRuns(_ plan: TrainerPlan, week: Int, longShare: Double = 1, longOffset: Int = 0, skipLong: Bool = false, longPauses: Int = 0) -> [TrainerRun] {
        let start = plan.weeks[week].start
        let workouts = plan.workouts
            .filter { $0.day >= start && $0.day < start.adding(days: 7) && $0.totalMeters > 0 && $0.kind != .optionalEasy }
            .sorted { $0.day < $1.day }
        return workouts.enumerated().compactMap { offset, workout in
            let id = Int64(1_000 + week * 50 + offset)
            if workout.kind == .long {
                if skipLong { return nil }
                return run(id, workout.day.adding(days: longOffset), km: workout.totalMeters / 1_000 * longShare, kind: .long, pauses: longPauses)
            }
            let quality = workout.kind == .threshold || workout.kind == .vo2max
            return run(id, workout.day, km: workout.totalMeters / 1_000, pace: 300, kind: quality ? .tempo : .easy, onTarget: quality ? 3 : nil, total: quality ? 3 : nil)
        }
    }

    private func longWorkout(_ plan: TrainerPlan, week: Int) throws -> TrainerWorkout {
        let start = plan.weeks[week].start
        return try #require(plan.workouts.first { $0.kind == .long && $0.day >= start && $0.day < start.adding(days: 7) })
    }

    @Test func fatigueRequestSurvivesTheNextWeekClose() throws {
        let original = plan()
        let wednesday = monday.adding(days: 2)
        let tired = TrainerEngine.adjust(
            original, history: baseHistory(), today: wednesday, now: now,
            trigger: .request(TrainerRequest(category: .fatigue, text: "cansaço", from: wednesday))
        )
        let history = baseHistory(extra: weekRuns(original, week: 0))
        let sunday = monday.adding(days: 6)
        let closed = TrainerEngine.adjust(tired, history: history, today: sunday, now: now, trigger: .weekEnded(1))
        let untouched = TrainerEngine.adjust(original, history: history, today: sunday, now: now, trigger: .weekEnded(1))

        #expect(tired.weeks[1].targetMeters < original.weeks[1].targetMeters)
        #expect(closed.weeks[1].targetMeters == tired.weeks[1].targetMeters)
        #expect(closed.weeks[1].targetMeters < untouched.weeks[1].targetMeters)
        #expect(closed.fatigueWeeks == [original.weeks[1].start: 0.9])
    }

    @Test func fatigueWeeksDecodeFromOldPlansAndClearOnRebuild() throws {
        let wednesday = monday.adding(days: 2)
        let tired = TrainerEngine.adjust(
            plan(), history: baseHistory(), today: wednesday, now: now,
            trigger: .request(TrainerRequest(category: .fatigue, text: "cansaço", from: wednesday))
        )
        let data = try JSONEncoder().encode(tired)
        #expect(try JSONDecoder().decode(TrainerPlan.self, from: data).fatigueWeeks == tired.fatigueWeeks)
        let old = try JSONEncoder().encode(plan())
        #expect(!String(decoding: old, as: UTF8.self).contains("fatigueWeeks"))
        #expect(try JSONDecoder().decode(TrainerPlan.self, from: old).fatigueWeeks.isEmpty)

        let rebuilt = TrainerEngine.adjust(
            tired, history: baseHistory(), today: wednesday, now: now,
            trigger: .request(TrainerRequest(category: .goalChanged, text: "nova meta", from: wednesday))
        )
        #expect(rebuilt.fatigueWeeks.isEmpty)
    }

    @Test func skippedLongHoldsTheProgression() throws {
        let original = plan()
        let nextMonday = monday.adding(days: 7)
        let skipped = TrainerEngine.adjust(
            original, history: baseHistory(extra: weekRuns(original, week: 0, skipLong: true)), today: nextMonday, now: now, trigger: .weekEnded(1)
        )
        let done = TrainerEngine.adjust(
            original, history: baseHistory(extra: weekRuns(original, week: 0)), today: nextMonday, now: now, trigger: .weekEnded(1)
        )
        let planned = try longWorkout(original, week: 0).totalMeters

        let long = try longWorkout(original, week: 0)
        #expect(done.heldLongs.isEmpty)
        #expect(skipped.heldLongs.isEmpty)
        #expect(skipped.skippedLongs == [long.day: original.weeks[1].start])
        #expect(skipped.weeks[1].longMeters == planned)
        #expect(skipped.weeks[1].longMeters < done.weeks[1].longMeters)
    }

    @Test func lateLongUndoesTheSkipHold() throws {
        let original = plan()
        let nextMonday = monday.adding(days: 7)
        let withoutLong = baseHistory(extra: weekRuns(original, week: 0, skipLong: true))
        let skipped = TrainerEngine.adjust(original, history: withoutLong, today: nextMonday, now: now, trigger: .weekEnded(1))
        let complete = baseHistory(extra: weekRuns(original, week: 0))
        let done = TrainerEngine.adjust(original, history: complete, today: nextMonday, now: now, trigger: .weekEnded(1))

        let triggers = TrainerEngine.pendingTriggers(skipped, history: complete, today: nextMonday)
        #expect(triggers == [.weekRevisited(1)])
        let revisited = TrainerEngine.adjust(skipped, history: complete, today: nextMonday, now: now, trigger: .weekRevisited(1))

        #expect(revisited.heldLongs.isEmpty)
        #expect(revisited.skippedLongs.isEmpty)
        #expect(revisited.weeks[1].longMeters == done.weeks[1].longMeters)
        #expect(revisited.weeks[1].targetMeters == done.weeks[1].targetMeters)
        #expect(TrainerEngine.pendingTriggers(revisited, history: complete, today: nextMonday).isEmpty)
    }

    @Test func longOnTheCloseDayIsNotTreatedAsSkipped() throws {
        let original = plan()
        let saturday = try longWorkout(original, week: 0).day
        let closed = TrainerEngine.adjust(
            original, history: baseHistory(extra: weekRuns(original, week: 0, skipLong: true)), today: saturday, now: now, trigger: .weekEnded(1)
        )
        let done = TrainerEngine.adjust(original, history: baseHistory(extra: weekRuns(original, week: 0)), today: saturday, now: now, trigger: .weekEnded(1))
        #expect(closed.heldLongs.isEmpty)
        #expect(closed.skippedLongs.isEmpty)
        #expect(closed.weeks[1].longMeters == done.weeks[1].longMeters)
    }

    @Test func longDoneOnTheRestDayCountsOnBothEnds() throws {
        let original = plan()
        let nextMonday = monday.adding(days: 7)
        let sundayFull = baseHistory(extra: weekRuns(original, week: 0, longOffset: 1))
        let firstHalf = weekRuns(original, week: 0, longShare: 0.5, longOffset: 1)
        let long = try longWorkout(original, week: 0)

        #expect(TrainerEngine.status(of: long, history: sundayFull, today: nextMonday, plan: original).status == .done)
        let streak = PlanStreak.week(original.weeks[0], plan: original, history: sundayFull, strength: .none, today: nextMonday)
        #expect(streak.longClosed == true)
        #expect(streak.counts)

        let first = TrainerEngine.adjust(original, history: baseHistory(extra: firstHalf), today: nextMonday, now: now, trigger: .weekEnded(1))
        #expect(first.heldLongs.isEmpty)
        let secondLong = try longWorkout(first, week: 1)
        let bothHalf = baseHistory(extra: firstHalf + weekRuns(first, week: 1, longShare: 0.5, longOffset: 1))
        let closed = TrainerEngine.adjust(first, history: bothHalf, today: original.weeks[2].start, now: now, trigger: .weekEnded(2))
        #expect(closed.heldLongs == [original.weeks[2].start: secondLong.totalMeters - 2_000])
    }

    @Test func qualityDoneOnAnEasyDayCountsAndIsUsedOnce() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let host = threshold.day.adding(days: 1)
        #expect(original.workouts.first { $0.day == host }?.kind == .easy)
        var runs = weekRuns(original, week: 0).filter { $0.day != threshold.day && $0.day != host }
        runs.append(run(2_001, host, km: threshold.totalMeters / 1_000, pace: 300, kind: .tempo, onTarget: 3, total: 3))
        let history = baseHistory(extra: runs)
        let sunday = start.adding(days: 6)

        #expect(TrainerEngine.status(of: threshold, history: history, today: sunday).status == .missed)
        #expect(TrainerEngine.status(of: threshold, history: history, today: sunday, plan: original).status == .done)
        let vo2 = try #require(original.workouts.first { $0.kind == .vo2max && $0.day >= start && $0.day < start.adding(days: 7) })
        let withoutVo2 = baseHistory(extra: runs.filter { $0.day != vo2.day })
        #expect(TrainerEngine.status(of: vo2, history: withoutVo2, today: sunday, plan: original).run == nil)
    }

    @Test func hostDayPointsToTheWorkoutDoneThere() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let host = threshold.day.adding(days: 1)
        var runs = weekRuns(original, week: 0, longOffset: 1).filter { $0.day != threshold.day && $0.day != host }
        runs.append(run(2_001, host, km: threshold.totalMeters / 1_000, pace: 300, kind: .tempo, onTarget: 3, total: 3))
        let history = baseHistory(extra: runs)
        let long = try longWorkout(original, week: 0)
        let sunday = start.adding(days: 6)

        #expect(TrainerEngine.hostedWorkout(on: host, plan: original, history: history, today: sunday)?.day == threshold.day)
        #expect(TrainerEngine.hostedWorkout(on: sunday, plan: original, history: history, today: sunday)?.day == long.day)
        #expect(TrainerEngine.hostedWorkout(on: threshold.day, plan: original, history: history, today: sunday) == nil)
        #expect(TrainerEngine.hostedWorkout(on: start, plan: original, history: history, today: sunday) == nil)
        #expect(TrainerEngine.status(of: threshold, history: history, today: sunday, plan: original).run?.day == host)
        let hostWorkout = try #require(original.workouts.first { $0.day == host })
        #expect(TrainerEngine.status(of: hostWorkout, history: history, today: sunday, plan: original).run == nil)
    }

    @Test func hostDayWaitsForThePlannedDay() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let host = threshold.day.adding(days: -1)
        let history = baseHistory(extra: [run(2_002, host, km: threshold.totalMeters / 1_000, pace: 300, kind: .tempo, onTarget: 3, total: 3)])

        #expect(TrainerEngine.hostedWorkout(on: host, plan: original, history: history, today: host) == nil)
        #expect(TrainerEngine.hostedWorkout(on: host, plan: original, history: history, today: threshold.day)?.day == threshold.day)
    }

    @Test func longSavedInTwoActivitiesIsSummed() throws {
        let original = plan()
        let long = try longWorkout(original, week: 0)
        var runs = weekRuns(original, week: 0, skipLong: true)
        runs.append(run(3_001, long.day, km: long.totalMeters / 1_000 * 0.6, kind: .long))
        runs.append(run(3_002, long.day, km: long.totalMeters / 1_000 * 0.4, kind: .easy))
        let history = baseHistory(extra: runs)
        let nextMonday = monday.adding(days: 7)

        let outcome = TrainerEngine.status(of: long, history: history, today: nextMonday, plan: original)
        #expect(outcome.status == .done)
        #expect(outcome.run?.activityId == 3_001)
        #expect(PlanStreak.week(original.weeks[0], plan: original, history: history, strength: .none, today: nextMonday).longClosed == true)
        let closed = TrainerEngine.adjust(original, history: history, today: nextMonday, now: now, trigger: .weekEnded(1))
        #expect(closed.heldLongs.isEmpty)
    }

    @Test func thresholdWithWarmupSavedApartUsesTheSessionBlocks() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let history = baseHistory(extra: [
            run(4_001, threshold.day, km: 3, pace: 340, kind: .easy),
            run(4_002, threshold.day, km: threshold.totalMeters / 1_000 - 3, pace: 260, kind: .tempo, onTarget: 2, total: 3),
        ])
        let outcome = TrainerEngine.status(of: threshold, history: history, today: start.adding(days: 6))
        #expect(outcome.status == .offTarget)
        #expect(outcome.run?.meters == threshold.totalMeters)
    }

    @Test func eightySevenPercentLongFailsOnEveryEnd() throws {
        let original = plan()
        let firstRuns = weekRuns(original, week: 0, longShare: 0.87)
        let history = baseHistory(extra: firstRuns)
        let nextMonday = monday.adding(days: 7)
        let first = TrainerEngine.adjust(original, history: history, today: nextMonday, now: now, trigger: .weekEnded(1))
        let streak = PlanStreak.week(original.weeks[0], plan: original, history: history, strength: .none, today: nextMonday)

        #expect(streak.longClosed == false)
        #expect(first.versions.last?.summary.contains("Foi uma falha isolada") == true)
        let both = baseHistory(extra: firstRuns + weekRuns(first, week: 1, longShare: 0.87))
        let closed = TrainerEngine.adjust(first, history: both, today: original.weeks[2].start, now: now, trigger: .weekEnded(2))
        #expect(closed.heldLongs == [original.weeks[2].start: try longWorkout(first, week: 1).totalMeters])
    }

    private func fadedWeekRuns(_ plan: TrainerPlan, week: Int, blocksOnTarget: Bool) throws -> [TrainerRun] {
        let long = try longWorkout(plan, week: week)
        var runs = weekRuns(plan, week: week, skipLong: true)
        runs.append(run(
            Int64(5_000 + week), long.day, km: long.totalMeters / 1_000, kind: .long, pauses: TrainerEngine.plannedPauses(of: long), fade: 9,
            onTarget: blocksOnTarget ? 4 : nil, total: blocksOnTarget ? 4 : nil
        ))
        return runs
    }

    @Test func fadeInBlocksModeHoldsTheProgressionLikeTheBlocks() throws {
        let original = plan(longMode: .blocks)
        let firstRuns = try fadedWeekRuns(original, week: 0, blocksOnTarget: false)
        let nextMonday = monday.adding(days: 7)
        let first = TrainerEngine.adjust(original, history: baseHistory(extra: firstRuns), today: nextMonday, now: now, trigger: .weekEnded(1))
        #expect(PlanStreak.week(original.weeks[0], plan: original, history: baseHistory(extra: firstRuns), strength: .none, today: nextMonday).longClosed == false)

        let history = baseHistory(extra: firstRuns + (try fadedWeekRuns(first, week: 1, blocksOnTarget: false)))
        let closed = TrainerEngine.adjust(first, history: history, today: original.weeks[2].start, now: now, trigger: .weekEnded(2))

        #expect(closed.heldLongs == [original.weeks[2].start: try longWorkout(first, week: 1).totalMeters])
        #expect(closed.versions.last?.summary.contains("queda de pace no km 9") == true)
    }

    @Test func fadeWithEveryBlockOnTargetIsNotAFailure() throws {
        let original = plan(longMode: .blocks)
        let firstRuns = try fadedWeekRuns(original, week: 0, blocksOnTarget: true)
        let nextMonday = monday.adding(days: 7)
        let first = TrainerEngine.adjust(original, history: baseHistory(extra: firstRuns), today: nextMonday, now: now, trigger: .weekEnded(1))

        let history = baseHistory(extra: firstRuns + (try fadedWeekRuns(first, week: 1, blocksOnTarget: true)))
        let closed = TrainerEngine.adjust(first, history: history, today: original.weeks[2].start, now: now, trigger: .weekEnded(2))

        #expect(first.heldLongs.isEmpty && closed.heldLongs.isEmpty)
        #expect(closed.versions.last?.summary.contains("queda de pace") == false)
        #expect(closed.versions.last?.summary.contains("falha") == false)
    }

    @Test func shortStrengthSessionDoesNotCount() {
        let original = plan()
        var history = baseHistory(extra: weekRuns(original, week: 0))
        history.strength = [TrainerStrengthDone(activityId: 7, day: monday, name: "Força", seconds: 90)]
        let sessions = [TrainerStrengthSession(weekday: 1, group: .core, legLoad: .light, name: "Core", source: .mfit)]
        let result = PlanStreak.week(
            original.weeks[0], plan: original, history: history, strength: PlanStrengthSchedule(mfit: sessions, plan: nil),
            today: monday.adding(days: 7)
        )
        #expect(result.strengthDone == 0)
        #expect(history.strengthDoneDays.isEmpty)
        var withPlan = original
        withPlan.strength = sessions
        #expect(TrainerEngine.strengthStatus(day: monday, plan: withPlan, history: history).first?.done == nil)
    }

    @Test func strengthOnAnotherDayCountsForTheWeek() throws {
        let sessions = [
            TrainerStrengthSession(weekday: 1, group: .upper, legLoad: .light, name: "Sup", source: .mfit),
            TrainerStrengthSession(weekday: 3, group: .lower, legLoad: .heavy, name: "MMII", source: .trainer),
        ]
        let tally = StrengthTally.week(start: monday, sessions: sessions, done: [monday: 1, monday.adding(days: 4): 1])
        #expect(tally == [
            StrengthSourceTally(source: .mfit, done: 1, planned: 1),
            StrengthSourceTally(source: .trainer, done: 1, planned: 1),
        ])
        let strengthPlan = StrengthPlan(
            objective: .strength, sessions: [sessions[1]], start: monday, validity: .weeks(4), builder: .trainer
        )
        #expect(strengthPlan.doneCount(done: [monday.adding(days: 4): 1, monday.adding(days: 5): 1, monday.adding(days: 8): 1]) == 2)
    }

    @Test func weeksLeftOpenCloseInOrderOnce() {
        let original = plan()
        let later = monday.adding(days: 21)
        let history = baseHistory(extra: weekRuns(original, week: 0) + weekRuns(original, week: 1))
        let triggers = TrainerEngine.pendingTriggers(original, history: history, today: later)
        #expect(triggers == [.weekEnded(1), .weekEnded(2), .weekEnded(3)])

        var current = original
        for trigger in triggers { current = TrainerEngine.adjust(current, history: history, today: later, now: now, trigger: trigger) }
        #expect(TrainerEngine.pendingTriggers(current, history: history, today: later).isEmpty)
        #expect(current.weeks.prefix(3) == original.weeks.prefix(3))
    }

    @Test func pendingClosesStopAtTheLimit() {
        let original = plan()
        let triggers = TrainerEngine.pendingTriggers(original, history: baseHistory(), today: monday.adding(days: 8 * 7))
        #expect(triggers == [.weekEnded(5), .weekEnded(6), .weekEnded(7), .weekEnded(8)])
    }

    @Test func optionalEasyIsNotPartOfTheStreakVolume() {
        let original = plan()
        let start = original.weeks[0].start
        let week = original.workouts.filter { $0.day >= start && $0.day < start.adding(days: 7) }
        let required = week.filter { $0.kind != .optionalEasy && $0.kind != .off }.reduce(0) { $0 + $1.totalMeters }
        #expect(week.contains { $0.kind == .optionalEasy && $0.totalMeters > 0 })
        let result = PlanStreak.week(original.weeks[0], plan: original, history: baseHistory(), strength: .none, today: monday.adding(days: 7))
        #expect(result.plannedMeters == required)
    }

    @Test func frozenAnalysisKeepsAnOldWeekResult() throws {
        let original = plan()
        var runs = weekRuns(original, week: 0)
        let tempo = try #require(runs.firstIndex { $0.kind == .tempo })
        runs[tempo].activeOnTarget = 1
        let fresh = baseHistory(extra: runs)
        let firstLook = monday.adding(days: 7)
        let first = PlanRunAnalyses.frozen(fresh, stored: [], analyzedFrom: firstLook.adding(days: -28), since: monday, now: now)
        #expect(PlanStreak.week(original.weeks[0], plan: original, history: first.history, strength: .none, today: firstLook).counts == false)

        let stripped = runs.map { run -> TrainerRun in
            var copy = run
            copy.activeOnTarget = nil
            copy.activeTotal = nil
            copy.pauses = nil
            copy.fadeKm = nil
            return copy
        }
        let later = monday.adding(days: 40)
        let bare = baseHistory(extra: stripped)
        #expect(PlanStreak.week(original.weeks[0], plan: original, history: bare, strength: .none, today: later).counts == true)
        let restored = PlanRunAnalyses.frozen(bare, stored: first.stored, analyzedFrom: later.adding(days: -28), since: monday, now: now)
        #expect(PlanStreak.week(original.weeks[0], plan: original, history: restored.history, strength: .none, today: later).counts == false)
        #expect(restored.stored.allSatisfy { $0.day >= monday })
        #expect(PlanRunAnalyses.decoded(PlanRunAnalyses.encoded(first.stored)).count == first.stored.count)
    }

    @Test func ceilingsKeepTheValueOfEachWeek() {
        let week = monday
        let old = PlanHeartRateCeiling(bpm: 150, seenAt: now)
        let recorded = PlanRunAnalyses.recording([monday.adding(days: -70): old], current: 148, week: week, since: monday.adding(days: -7), now: now)
        #expect(recorded.mapValues(\.bpm) == [week: 148])
        let entries = PlanRunAnalyses.ceilingEntries([week: PlanHeartRateCeiling(bpm: 148, seenAt: now), week.adding(days: 7): PlanHeartRateCeiling(bpm: 152, seenAt: now)])
        #expect(PlanRunAnalyses.ceilings(entries + ["\(week.iso)|150", "lixo"]).mapValues(\.bpm) == [week: 148, week.adding(days: 7): 152])
    }

    @Test func closedChallengeWeekKeepsItsHeartRateCeiling() {
        let original = plan()
        var history = baseHistory()
        history.runs = history.runs.map { run in
            var copy = run
            if run.kind == .easy { copy.averageHeartRate = 160 }
            return copy
        }
        history.runs += weekRuns(original, week: 0).map { run in
            var copy = run
            if run.kind == .easy { copy.averageHeartRate = 140 }
            return copy
        }
        let today = original.weeks[1].start.adding(days: 1)
        #expect(original.weeks[0].phase == original.weeks[1].phase)
        let kept = PhaseChallenges.state(
            plan: original, history: history, today: today, heartRateCeiling: 130, completed: [],
            heartRateCeilings: [original.weeks[0].start: 150]
        )
        let moved = PhaseChallenges.state(plan: original, history: history, today: today, heartRateCeiling: 130, completed: [])

        #expect(kept.completed.contains { $0.hasSuffix(PhaseChallengeKind.easyHeartRate.rawValue) })
        #expect(moved.completed.isEmpty)
    }
}

extension TrainerWeekCloseRegressionTests {
    private func closingInOrder(_ start: TrainerPlan, _ history: TrainerHistory, today: Day) -> TrainerPlan {
        TrainerEngine.pendingTriggers(start, history: history, today: today).reduce(start) { plan, trigger in
            TrainerEngine.adjust(plan, history: history, today: today, now: now, trigger: trigger)
        }
    }

    @Test func sundayWithoutLongHoldsOnTheNextOpeningOnce() throws {
        let original = plan()
        let long = try longWorkout(original, week: 0)
        let nextMonday = monday.adding(days: 7)
        let history = baseHistory(extra: weekRuns(original, week: 0, skipLong: true))
        let done = TrainerEngine.adjust(original, history: baseHistory(extra: weekRuns(original, week: 0)), today: nextMonday, now: now, trigger: .weekEnded(1))

        let published = TrainerEngine.adjust(original, history: history, today: long.day, now: now, trigger: .weekEnded(1))
        #expect(published.heldLongs.isEmpty && published.skippedLongs.isEmpty)
        #expect(published.weeks[1].longMeters == done.weeks[1].longMeters)

        #expect(TrainerEngine.pendingTriggers(published, history: history, today: nextMonday) == [.weekRevisited(1)])
        let held = closingInOrder(published, history, today: nextMonday)
        #expect(held.weeks[1].longMeters == long.totalMeters)
        #expect(held.weeks[1].longMeters < done.weeks[1].longMeters)
        #expect(held.versions.last?.summary == "O longão de \(TrainerEngineText.date(long.day)) não foi feito. O próximo longão repete a distância, e o esqueleto atrasa uma semana.")
        #expect(TrainerEngine.pendingTriggers(held, history: history, today: nextMonday).isEmpty)
        #expect(TrainerEngine.pendingTriggers(held, history: history, today: nextMonday.adding(days: 3)).isEmpty)
    }

    @Test func sundayLongAfterTheSaturdayCloseIsNotSkipped() throws {
        let original = plan()
        let long = try longWorkout(original, week: 0)
        let nextMonday = monday.adding(days: 7)
        let published = TrainerEngine.adjust(
            original, history: baseHistory(extra: weekRuns(original, week: 0, skipLong: true)), today: long.day, now: now, trigger: .weekEnded(1)
        )
        let sunday = baseHistory(extra: weekRuns(original, week: 0, longOffset: 1))
        let done = TrainerEngine.adjust(original, history: sunday, today: nextMonday, now: now, trigger: .weekEnded(1))

        let revisited = closingInOrder(published, sunday, today: nextMonday)
        #expect(revisited.heldLongs.isEmpty && revisited.skippedLongs.isEmpty)
        #expect(revisited.weeks[1].longMeters == done.weeks[1].longMeters)
    }

    @Test func lateLongKeepsTheHoldOfAnEarlierFailure() throws {
        var current = plan()
        var runs: [TrainerRun] = []
        for week in 0..<2 {
            runs += weekRuns(current, week: week, longShare: week == 1 ? 0.5 : 1)
            current = closingInOrder(current, baseHistory(extra: runs), today: current.weeks[week + 1].start)
        }
        runs += weekRuns(current, week: 2, longShare: 0.5)
        current = closingInOrder(current, baseHistory(extra: runs), today: current.weeks[3].start)
        #expect(current.weeks[3].isRecovery && !current.heldLongs.isEmpty)

        let recoveryLong = try longWorkout(current, week: 3)
        let fifthWeek = current.weeks[4].start
        let reference = closingInOrder(current, baseHistory(extra: runs + weekRuns(current, week: 3)), today: fifthWeek)
        let skippedRuns = runs + weekRuns(current, week: 3, skipLong: true)
        let skipped = closingInOrder(current, baseHistory(extra: skippedRuns), today: fifthWeek)
        #expect(skipped.weeks[4].longMeters == reference.weeks[4].longMeters)
        #expect(skipped.skippedLongs.isEmpty)

        let late = baseHistory(extra: skippedRuns + [run(9_999, recoveryLong.day, km: recoveryLong.totalMeters / 1_000, kind: .long)])
        let recovered = closingInOrder(skipped, late, today: fifthWeek)
        #expect(recovered.heldLongs == reference.heldLongs)
        #expect(recovered.weeks[4].longMeters == reference.weeks[4].longMeters)
    }

    @Test func lateLongUndoesASkipClosedInBatch() throws {
        let original = plan()
        let long = try longWorkout(original, week: 0)
        let today = original.weeks[2].start
        let skippedRuns = weekRuns(original, week: 0, skipLong: true) + weekRuns(original, week: 1)
        let reference = closingInOrder(original, baseHistory(extra: weekRuns(original, week: 0) + weekRuns(original, week: 1)), today: today)

        let batch = closingInOrder(original, baseHistory(extra: skippedRuns), today: today)
        #expect(batch.weeks[2].longMeters == long.totalMeters)
        #expect(batch.skippedLongs == [long.day: today])

        let late = baseHistory(extra: skippedRuns + [run(8_888, long.day, km: long.totalMeters / 1_000, kind: .long)])
        #expect(TrainerEngine.pendingTriggers(batch, history: late, today: today) == [.weekRevisited(1)])
        let recovered = closingInOrder(batch, late, today: today)
        #expect(recovered.skippedLongs.isEmpty && recovered.heldLongs.isEmpty)
        #expect(recovered.weeks[2].longMeters == reference.weeks[2].longMeters)
    }

    @Test func skipOutsideTheRevisitWindowDoesNotHold() throws {
        let original = plan()
        let today = original.weeks[3].start
        let rest = weekRuns(original, week: 1) + weekRuns(original, week: 2)
        let reference = closingInOrder(original, baseHistory(extra: weekRuns(original, week: 0) + rest), today: today)
        let batch = closingInOrder(original, baseHistory(extra: weekRuns(original, week: 0, skipLong: true) + rest), today: today)

        #expect(batch.versions.filter { if case .weekEnded = $0.trigger { true } else { false } }.count == 3)
        #expect(batch.heldLongs.isEmpty && batch.skippedLongs.isEmpty)
        #expect(batch.weeks[4].longMeters == reference.weeks[4].longMeters)
    }

    @Test func movedQualityLeavesTheHostDayOpen() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let host = try #require(original.workouts.first { $0.day == threshold.day.adding(days: 1) && $0.kind == .easy })
        var runs = weekRuns(original, week: 0).filter { $0.day != threshold.day && $0.day != host.day }
        runs.append(run(2_001, host.day, km: threshold.totalMeters / 1_000, pace: 300, kind: .tempo, onTarget: 3, total: 3))
        let history = baseHistory(extra: runs)
        let sunday = start.adding(days: 6)

        #expect(TrainerEngine.status(of: threshold, history: history, today: sunday, plan: original).run?.activityId == 2_001)
        let hostOutcome = TrainerEngine.status(of: host, history: history, today: sunday, plan: original)
        #expect(hostOutcome.run == nil)
        #expect(hostOutcome.status != .done)
    }

    @Test func pastFatigueWeeksArePruned() throws {
        let original = plan()
        let wednesday = monday.adding(days: 2)
        let tired = TrainerEngine.adjust(
            original, history: baseHistory(), today: wednesday, now: now,
            trigger: .request(TrainerRequest(category: .fatigue, text: "cansaço", from: wednesday))
        )
        let first = TrainerEngine.adjust(
            tired, history: baseHistory(extra: weekRuns(original, week: 0)), today: original.weeks[1].start, now: now, trigger: .weekEnded(1)
        )
        #expect(first.fatigueWeeks == [original.weeks[1].start: 0.9])
        let second = TrainerEngine.adjust(
            first, history: baseHistory(extra: weekRuns(original, week: 0) + weekRuns(first, week: 1)), today: original.weeks[2].start, now: now,
            trigger: .weekEnded(2)
        )
        #expect(second.fatigueWeeks.isEmpty)
    }

    @Test func scoreboardPlannedLeavesTheOptionalOut() throws {
        let original = plan()
        let start = original.weeks[0].start
        let week = original.workouts.filter { $0.day >= start && $0.day < start.adding(days: 7) }
        #expect(week.contains { $0.kind == .optionalEasy && $0.totalMeters > 0 })
        let required = week.filter { $0.kind != .optionalEasy }.reduce(0) { $0 + $1.totalMeters }
        let board = try #require(TrainerEngine.scoreboard(plan: original, history: baseHistory(), week: 1))
        #expect(board.plannedMeters == required)
    }

    @Test func newestRunAnalysisWinsWithoutChurn() throws {
        let tempo = run(5_001, monday, km: 10, pace: 300, kind: .tempo, onTarget: 2, total: 3)
        var better = tempo
        better.activeOnTarget = 3
        let older = PlanRunAnalysis(run: tempo, analyzedAt: now)
        let newer = PlanRunAnalysis(run: better, analyzedAt: now.addingTimeInterval(60))
        let synced = PlanRunAnalyses.encoded([older]) + PlanRunAnalyses.encoded([newer])
        #expect(PlanRunAnalyses.decoded(synced) == [newer])
        #expect(PlanRunAnalyses.decoded(synced.reversed()) == [newer])

        let later = now.addingTimeInterval(3_600)
        let same = PlanRunAnalyses.frozen(TrainerHistory(runs: [better]), stored: [newer], analyzedFrom: monday, since: monday, now: later)
        #expect(same.stored == [newer])
        var bare = better
        bare.activeOnTarget = nil
        bare.activeTotal = nil
        let poorer = PlanRunAnalyses.frozen(TrainerHistory(runs: [bare]), stored: [newer], analyzedFrom: monday, since: monday, now: later)
        #expect(poorer.stored == [newer])
        let changed = PlanRunAnalyses.frozen(TrainerHistory(runs: [tempo]), stored: [newer], analyzedFrom: monday, since: monday, now: later)
        #expect(changed.stored == [PlanRunAnalysis(run: tempo, analyzedAt: later)])
    }

    @Test func newerAnalysisVersionReplacesAnOlderFade() throws {
        let original = plan()
        var long = try #require(weekRuns(original, week: 0).first { $0.kind == .long })
        long.fadeKm = 14
        let versionField = "\"version\":\(PlanRunAnalysisConstants.analysisVersion)"
        let legacyJSON = try #require(String(data: JSONEncoder().encode(PlanRunAnalysis(run: long, analyzedAt: now)), encoding: .utf8))
            .replacingOccurrences(of: ",\(versionField)", with: "").replacingOccurrences(of: "\(versionField),", with: "")
        let legacy = try #require(PlanRunAnalyses.decoded([legacyJSON]).first)
        #expect(legacy.version == nil)
        #expect(legacy.fadeKm == 14)

        var fixed = long
        fixed.fadeKm = nil
        let later = now.addingTimeInterval(3_600)
        let refreshed = PlanRunAnalyses.frozen(TrainerHistory(runs: [fixed]), stored: [legacy], analyzedFrom: monday, since: monday, now: later)
        #expect(refreshed.stored == [PlanRunAnalysis(run: fixed, analyzedAt: later)])

        let synced = PlanRunAnalyses.encoded(refreshed.stored) + [legacyJSON.replacingOccurrences(of: "\"analyzedAt\":", with: "\"analyzedAt\":9")]
        #expect(PlanRunAnalyses.decoded(synced).first?.fadeKm == nil)
    }

    @Test func latestSeenCeilingWinsAcrossDevices() {
        let week = monday
        let entries = ["\(week.iso)|150|100", "\(week.iso)|148|200", "\(week.iso)|140|50"]
        #expect(PlanRunAnalyses.ceilings(entries).mapValues(\.bpm) == [week: 148])
        #expect(PlanRunAnalyses.ceilings(entries.reversed()).mapValues(\.bpm) == [week: 148])

        let seen = PlanHeartRateCeiling(bpm: 148, seenAt: now)
        let later = now.addingTimeInterval(3_600)
        #expect(PlanRunAnalyses.recording([week: seen], current: 148, week: week, since: week, now: later) == [week: seen])
        #expect(PlanRunAnalyses.recording([week: seen], current: 152, week: week, since: week, now: later) == [week: PlanHeartRateCeiling(bpm: 152, seenAt: later)])
    }

    @Test(arguments: [true, false]) func recreatingThePlanDismissesTheSkip(goalChanged: Bool) throws {
        let original = plan()
        let nextMonday = monday.adding(days: 7)
        let tuesday = nextMonday.adding(days: 1)
        let history = baseHistory(extra: weekRuns(original, week: 0, skipLong: true))
        let skipped = TrainerEngine.adjust(original, history: history, today: nextMonday, now: now, trigger: .weekEnded(1))
        #expect(!skipped.skippedLongs.isEmpty)

        let trigger: TrainerTrigger = goalChanged
            ? .request(TrainerRequest(category: .goalChanged, text: "nova meta", from: tuesday))
            : .edited(TrainerEdit(paceOverrides: [.threshold: original.paces.threshold - 6]))
        let rebuilt = TrainerEngine.adjust(skipped, history: history, today: tuesday, now: now, trigger: trigger)
        #expect(rebuilt.versions.count == skipped.versions.count + 1)
        #expect(rebuilt.heldLongs.isEmpty)
        #expect(TrainerEngine.pendingTriggers(rebuilt, history: history, today: tuesday).isEmpty)
        #expect(!TrainerEngine.pendingTriggers(rebuilt, history: history, today: tuesday.adding(days: 7)).contains(.weekRevisited(1)))
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(rebuilt))
        #expect(TrainerEngine.pendingTriggers(decoded, history: history, today: tuesday).isEmpty)
    }

    @Test func failThenSkipClosedInBatchKeepsTheFailureHold() throws {
        let original = plan()
        let today = original.weeks[3].start
        let failRuns = weekRuns(original, week: 0, longShare: 0.5) + weekRuns(original, week: 1, longShare: 0.5)
        let skipRuns = weekRuns(original, week: 2, skipLong: true)
        let reference = closingInOrder(original, baseHistory(extra: failRuns + weekRuns(original, week: 2)), today: today)
        let batch = closingInOrder(original, baseHistory(extra: failRuns + skipRuns), today: today)
        let long = try longWorkout(original, week: 2)
        #expect(batch.skippedLongs[long.day] != nil)
        #expect(!batch.heldLongs.isEmpty)

        let late = baseHistory(extra: failRuns + skipRuns + [run(7_777, long.day, km: long.totalMeters / 1_000, kind: .long)])
        let recovered = closingInOrder(batch, late, today: today)
        #expect(recovered.skippedLongs.isEmpty)
        #expect(recovered.heldLongs == reference.heldLongs)
        #expect(!recovered.heldLongs.isEmpty)
        #expect(recovered.weeks[3].longMeters == reference.weeks[3].longMeters)
        #expect(TrainerEngine.pendingTriggers(recovered, history: late, today: today).isEmpty)
    }

    @Test func saturdayLongStaysOpenOnSunday() throws {
        let original = plan()
        let sunday = monday.adding(days: 6)
        let history = baseHistory(extra: weekRuns(original, week: 0, skipLong: true).filter { $0.day < sunday })
        let result = PlanStreak.week(original.weeks[0], plan: original, history: history, strength: .none, today: sunday)
        #expect(result.strongMissed == 0)
        #expect(result.gaps.contains(.long))
        #expect(result.canStillCount)
    }
}
