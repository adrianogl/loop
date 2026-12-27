import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct PlanStreakTests {
    private let plan = makePlan()

    private func session(_ weekday: Int) -> TrainerStrengthSession {
        TrainerStrengthSession(weekday: weekday, group: .core, legLoad: .light, name: "Core")
    }

    private func schedule(_ sessions: [TrainerStrengthSession], start: Day = monday, weeks: Int = 30) -> PlanStrengthSchedule {
        PlanStrengthSchedule(mfit: [], plan: StrengthPlan(objective: .strength, sessions: sessions, start: start, validity: .weeks(weeks), builder: .trainer))
    }

    @Test func weekDoneAsPlannedCounts() {
        let results = PlanStreak.weeks(plan: plan, history: history(plan, done: 1), strength: .none, today: monday.adding(days: 14))

        #expect(results.count == 3)
        #expect(results.prefix(2).allSatisfy { $0.isClosed && $0.counts })
        #expect(results[2].isClosed == false)
    }

    @Test func volumeBelowEightyPercentBreaks() {
        let results = PlanStreak.weeks(plan: plan, history: history(plan, done: 0.7), strength: .none, today: monday.adding(days: 7))

        #expect(results.first?.counts == false)
    }

    @Test func extraKilometersDoNotRaiseTheScore() {
        let exact = PlanStreak.weeks(plan: plan, history: history(plan, done: 1), strength: .none, today: monday.adding(days: 7))
        let extra = PlanStreak.weeks(plan: plan, history: history(plan, done: 1.3), strength: .none, today: monday.adding(days: 7))

        #expect(exact.first?.score?.value == extra.first?.score?.value)
        #expect(exact.first?.counts == extra.first?.counts)
    }

    @Test func strengthNeedsHalfOfTheSessions() {
        let base = history(plan, done: 1)
        let one = TrainerHistory(runs: base.runs, strength: [TrainerStrengthDone(activityId: 1, day: monday.adding(days: 1), name: "Força", seconds: 2_400)])
        let sessions = [session(2), session(4)]

        let withOne = PlanStreak.weeks(plan: plan, history: one, strength: schedule(sessions), today: monday.adding(days: 7))
        let withNone = PlanStreak.weeks(plan: plan, history: base, strength: schedule(sessions), today: monday.adding(days: 7))

        #expect(withOne.first?.counts == true)
        #expect(withOne.first?.strengthDone == 1)
        #expect(withNone.first?.counts == false)
    }

    @Test func twoSessionsOnTheSameDayCloseWithTwoActivities() {
        let base = history(plan, done: 1)
        let tuesday = monday.adding(days: 1)
        let done = (1...2).map { TrainerStrengthDone(activityId: Int64($0), day: tuesday, name: "Força", seconds: 2_400) }
        let both = PlanStrengthSchedule(mfit: [TrainerStrengthSession(weekday: 2, group: .upper, legLoad: .light, name: "Sup", source: .mfit)], plan: schedule([session(2)]).plan)
        func strengthDone(_ count: Int, _ schedule: PlanStrengthSchedule) -> Int? {
            let history = TrainerHistory(runs: base.runs, strength: Array(done.prefix(count)))
            return PlanStreak.weeks(plan: plan, history: history, strength: schedule, today: monday.adding(days: 7)).first?.strengthDone
        }
        #expect(strengthDone(1, both) == 1)
        #expect(strengthDone(2, both) == 2)
        #expect(strengthDone(2, schedule([session(2), session(4)])) == 1)
    }

    @Test func daysBeforeTheRaceHaveNoPlannedStrength() {
        let week = (0..<7).map { monday.adding(days: $0) }
        let value = schedule([session(2), session(5)])
        #expect(PlanStreak.strengthPlanned(value, days: week) == 2)
        #expect(PlanStreak.strengthPlanned(value, days: week, raceDay: monday.adding(days: 6)) == 1)
    }

    @Test func lightWeekCountsWithItsOwnPlan() throws {
        let light = try #require(plan.weeks.first { PlanStreak.isLight($0, plan: plan) })
        let results = PlanStreak.weeks(plan: plan, history: history(plan, done: 1), strength: .none, today: light.start.adding(days: 7))

        #expect(results.first { $0.start == light.start }?.counts == true)
    }

    @Test func openWeekListsWhatIsMissing() throws {
        let long = try #require(plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == monday })
        let results = PlanStreak.weeks(plan: plan, history: TrainerHistory(runs: []), strength: schedule([session(2)]), today: long.day.adding(days: -1))
        let gaps = try #require(results.first?.gaps)

        #expect(gaps.contains(.long))
        #expect(gaps.contains(.strength(1)))
    }

    @Test func streakPausesWithoutPlanAndBreaksOnMissedWeek() {
        let weeks: [PlanStreakWeek] = [
            PlanStreakWeek(start: monday, counted: true, score: 80),
            PlanStreakWeek(start: monday.adding(days: 7), counted: true, score: 82),
            PlanStreakWeek(start: monday.adding(days: 14), counted: false, score: 50),
            PlanStreakWeek(start: monday.adding(days: 21), counted: true, score: 90),
            PlanStreakWeek(start: monday.adding(days: 42), counted: true, score: 88),
        ]

        #expect(PlanStreak.summary(weeks) == PlanStreakSummary(current: 2, record: 2))
        #expect(PlanStreak.summary(Array(weeks.prefix(2))) == PlanStreakSummary(current: 2, record: 2))
        #expect(PlanStreak.summary([]) == PlanStreakSummary(current: 0, record: 0))
    }

    @Test func mergeKeepsTheBestOfStoredAndFresh() {
        let stored = [PlanStreakWeek(start: monday, counted: true, score: 70)]
        let results = PlanStreak.weeks(plan: plan, history: history(plan, done: 0.5), strength: .none, today: monday.adding(days: 7))
        let merged = PlanStreak.merged(stored, with: results)

        #expect(merged.count == 1)
        #expect(merged[0].counted == true)
        #expect(merged[0].score == max(70, results[0].score?.value ?? 0))
    }

    @Test func scoreWeightsMissingPartsOut() {
        let runs = [
            TrainerRun(activityId: 1, day: monday, meters: 5_000, seconds: 1_500, kind: .easy, score: 70),
            TrainerRun(activityId: 2, day: monday.adding(days: 2), meters: 5_000, seconds: 1_500, kind: .easy, score: 90),
        ]
        let score = PlanStreak.score(start: monday, runs: runs, planned: 10_000, done: 10_000, strengthDone: 1, strengthPlanned: 2, history: TrainerHistory(runs: runs))

        #expect(score?.execution == 80)
        #expect(score?.volumePercent == 100)
        #expect(score?.sleepScore == nil)
        #expect(score?.value == 79)
    }

    @Test func weekScoreLeavesFreeRunsOut() {
        let runs = [
            TrainerRun(activityId: 1, day: monday, meters: 5_000, seconds: 1_500, kind: .easy, score: 90),
            TrainerRun(activityId: 2, day: monday.adding(days: 2), meters: 5_000, seconds: 1_500, kind: .easy, score: 10, isFree: true),
        ]
        let score = PlanStreak.score(start: monday, runs: runs, planned: 10_000, done: 10_000, strengthDone: 0, strengthPlanned: 0, history: TrainerHistory(runs: runs))

        #expect(score?.execution == 90)
    }

    @Test func weekWithOnlyFreeRunsHasNoExecution() {
        let runs = [TrainerRun(activityId: 1, day: monday, meters: 5_000, seconds: 1_500, kind: .easy, score: 30, isFree: true)]
        let score = PlanStreak.score(start: monday, runs: runs, planned: 10_000, done: 5_000, strengthDone: 0, strengthPlanned: 0, history: TrainerHistory(runs: runs))

        #expect(score?.execution == nil)
        #expect(score?.value == 50)
    }

    @Test func sleepComparesWithTheReadinessBaseline() {
        var sleep: [Day: Int] = [:]
        for offset in 1...30 { sleep[monday.adding(days: -offset)] = 8 * 3_600 }
        for offset in 0..<5 { sleep[monday.adding(days: offset)] = 8 * 3_600 - 2_700 }
        let result = PlanStreak.sleep(start: monday, history: TrainerHistory(runs: [], sleepSeconds: sleep))

        #expect(result?.score == 50)
        #expect(result?.seconds == Double(8 * 3_600 - 2_700))
    }

    @Test func aboveExpectedNeedsTwoWeeksAndTenPoints() {
        #expect(PlanStreak.isAboveExpected(96, previous: [55, 70, 62]))
        #expect(!PlanStreak.isAboveExpected(96, previous: [80]))
        #expect(!PlanStreak.isAboveExpected(84, previous: [80, 78]))
    }

    @Test func scoreBarsShowFiveWeeksAndMarkAboveExpected() {
        let ledger = [55, 70, 96, 62, 60, 58].enumerated().map { PlanStreakWeek(start: monday.adding(days: $0.offset * 7), counted: true, score: $0.element) }
        let shown = monday.adding(days: 42)
        let bars = PlanStreak.scoreBars(ledger, shown: shown, score: 84)

        #expect(bars.map(\.value) == [96, 62, 60, 58, 84])
        #expect(bars.last?.isShown == true)
        #expect(bars.first?.isAboveExpected == true)
        #expect(bars.last?.isAboveExpected == true)
        #expect(bars[1].isAboveExpected == false)
    }

    @Test func endingThePlanMidWeekJudgesOnlyTheActiveDays() throws {
        let second = monday.adding(days: 7)
        let first = try #require(plan.workouts.filter { $0.day >= second && $0.kind != .off }.min { $0.day < $1.day })
        var ended = plan
        ended.endedOn = first.day
        let done = history(plan, done: 1)
        let runs = TrainerHistory(runs: done.runs.filter { $0.day <= first.day })

        let results = PlanStreak.weeks(plan: ended, history: runs, strength: .none, today: first.day.adding(days: 3))
        let cut = try #require(results.first { $0.start == second })

        #expect(cut.isClosed)
        #expect(cut.counts)
        #expect(cut.plannedMeters == first.totalMeters)

        var beforeAny = plan
        beforeAny.endedOn = second.adding(days: -1)
        let paused = PlanStreak.weeks(plan: beforeAny, history: done, strength: .none, today: second.adding(days: 3))
        #expect(!paused.contains { $0.start == second })
    }

    @Test func trainerStrengthCountsOnlyWhileTheStrengthPlanIsActive() {
        let sessions = [session(2), session(4)]
        let done = history(plan, done: 1)
        let today = monday.adding(days: 7 * 7)

        let createdInWeekSix = PlanStreak.weeks(plan: plan, history: done, strength: schedule(sessions, start: monday.adding(days: 35)), today: today)
        let expired = PlanStreak.weeks(plan: plan, history: done, strength: schedule(sessions, weeks: 2), today: today)
        let mfit = PlanStreak.weeks(plan: plan, history: done, strength: PlanStrengthSchedule(mfit: sessions.map { var copy = $0; copy.source = .mfit; return copy }, plan: nil), today: today)

        #expect(createdInWeekSix.prefix(5).allSatisfy { $0.strengthPlanned == 0 && $0.counts })
        #expect(createdInWeekSix[5].strengthPlanned == 2)
        #expect(createdInWeekSix[5].counts == false)
        #expect(expired.prefix(2).allSatisfy { $0.strengthPlanned == 2 })
        #expect(expired.dropFirst(2).allSatisfy { $0.strengthPlanned == 0 })
        #expect(mfit.allSatisfy { $0.strengthPlanned == 2 })
        #expect(createdInWeekSix.prefix(5).allSatisfy { !$0.gaps.contains { if case .strength = $0 { true } else { false } } })
    }
}
