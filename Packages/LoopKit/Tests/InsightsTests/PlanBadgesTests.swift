import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct PlanBadgesTests {
    private let plan = makePlan()

    private var end: Day { plan.weeks.map(\.start).max()?.adding(days: 6) ?? monday }

    @Test func longMilestonesPointToTheRunThatReachedThem() throws {
        let done = history(plan, done: 1)
        let board = PlanBadges.board(plan: plan, history: done, strength: .none, records: [], stored: [], today: end)
        let longs = board.badges.filter { $0.kind == .long }

        #expect(!longs.isEmpty)
        for badge in longs {
            let earned = try #require(badge.earned)
            let run = try #require(done.runs.first { $0.activityId == earned.activityId })
            let km = try #require(Int(badge.id.split(separator: "-").last ?? ""))
            #expect(run.meters >= Double(km) * 980)
            #expect(run.day == earned.day)
        }
    }

    @Test func qualityOffTargetClosesThePhaseBadge() throws {
        let done = history(plan, done: 1)
        let first = try #require(plan.workouts.filter { $0.kind == .threshold }.min { $0.day < $1.day })
        let runs = done.runs.map { run in
            guard run.day == first.day else { return run }
            var missed = run
            missed.activeOnTarget = 2
            missed.activeTotal = 5
            return missed
        }
        let today = first.day.adding(days: 1)
        let board = PlanBadges.board(plan: plan, history: TrainerHistory(runs: runs), strength: .none, records: [], stored: [], today: today)
        let phase = try #require(plan.weeks.first { $0.start == first.day.isoWeekStart }?.phase)
        let badge = try #require(board.badges.first { $0.id == "threshold-\(phase.rawValue)" })

        #expect(badge.earned == nil)
        #expect(badge.isOpen == false)
    }

    @Test func storedBadgesSurviveHistoryChanges() {
        let block = PlanBadges.blockKey(plan)
        let saved = PlanBadgeEarned(id: "long-15", block: block, kind: .long, title: "Longão 15 km", day: monday.adding(days: 5), activityId: 42)
        let board = PlanBadges.board(plan: plan, history: TrainerHistory(runs: []), strength: .none, records: [], stored: [saved], today: monday.adding(days: 7))

        #expect(board.badges.contains { $0.id == "long-15" && $0.earned == saved })
        #expect(PlanBadges.newlyEarned(board, stored: [saved]).isEmpty)
    }

    @Test func improvedRecordsAndGoalBecomeBadges() {
        let records = [
            PlanBadgeRecord(meters: 10_000, seconds: 2_400, activityId: 7, day: monday.adding(days: 9), improved: true),
            PlanBadgeRecord(meters: 5_000, seconds: 1_150, activityId: 8, day: monday.adding(days: 10), improved: false),
            PlanBadgeRecord(meters: 21_097.5, seconds: 5_600, activityId: 9, day: monday.adding(days: 20), improved: true),
        ]
        let board = PlanBadges.board(plan: plan, history: TrainerHistory(runs: []), strength: .none, records: records, stored: [], today: monday.adding(days: 21))

        #expect(board.badges.first { $0.id == "record-10000" }?.earned?.activityId == 7)
        #expect(!board.badges.contains { $0.id == "record-5000" })
        #expect(board.badges.first { $0.kind == .goal }?.earned?.activityId == 9)
    }

    @Test func repeatedBadgesNameTheirPlanWeek() throws {
        let board = PlanBadges.board(plan: plan, history: history(plan, done: 1), strength: .none, records: [], stored: [], today: end)
        let light = board.badges.filter { $0.kind == .lightWeek }
        let lightWeeks = plan.weeks.filter { PlanStreak.isLight($0, plan: plan) }.sorted { $0.start < $1.start }

        #expect(light.count > 1)
        #expect(light.map(\.title) == lightWeeks.map { "Semana leve · sem \($0.index)" })
        #expect(light.compactMap(\.earned).allSatisfy { earned in light.contains { $0.title == earned.title } })
        #expect(Set(board.badges.map(\.title)).count == board.badges.count)
    }

    @Test func nextIsTheOpenBadgeClosestToDone() throws {
        let board = PlanBadges.board(plan: plan, history: history(plan, done: 1), strength: .none, records: [], stored: [], today: monday.adding(days: 14))
        let next = try #require(board.next)

        #expect(next.earned == nil)
        #expect(next.isOpen)
    }

    @Test func boardSplitsBadgesIntoEarnedOpenAndClosed() throws {
        let board = PlanBadges.board(plan: plan, history: history(plan, done: 1), strength: .none, records: [], stored: [], today: monday.adding(days: 14))
        let shares = board.open.dropFirst().map { $0.progress?.share ?? 0 }
        let days = board.earned.compactMap { $0.earned?.day }

        #expect(board.open.first?.id == board.next?.id)
        #expect(shares == shares.sorted(by: >))
        #expect(days == days.sorted())
        #expect(Set((board.earned + board.open + board.closed).map(\.id)) == Set(board.badges.map(\.id)))
        #expect(board.earned.count + board.open.count + board.closed.count == board.badges.count)
    }

    @Test func badgesWithoutProgressCarryTheirDay() throws {
        let board = PlanBadges.board(plan: plan, history: TrainerHistory(runs: []), strength: .none, records: [], stored: [], today: monday)
        let light = board.badges.filter { $0.kind == .lightWeek }

        #expect(!light.isEmpty)
        #expect(light.allSatisfy { badge in plan.weeks.contains { $0.start == badge.dueDay } })
        #expect(board.badges.first { $0.kind == .goal }?.dueDay == plan.target.date)
    }

    @Test func storageRoundTripKeepsTheEarliestDay() throws {
        let early = PlanBadgeEarned(id: "goal-21097", block: "b", kind: .goal, title: "Meta da prova", day: monday, activityId: 1)
        let late = PlanBadgeEarned(id: "goal-21097", block: "b", kind: .goal, title: "Meta da prova", day: monday.adding(days: 3), activityId: 2)
        let entries = try [late, early].map { try #require(PlanBadges.encoded($0)) }

        #expect(PlanBadges.decoded(entries + ["lixo"]) == [early])
    }

    @Test func blockKeySurvivesAdjustmentsAndEdits() {
        let key = PlanBadges.blockKey(plan)
        let later = monday.adding(days: 21)
        let light = TrainerEngine.adjust(plan, history: history(plan, done: 1), today: later, now: now, trigger: .lightWeek(monday.adding(days: 28)))
        let request = TrainerEngine.adjust(plan, history: history(plan, done: 1), today: later, now: now, trigger: .longModeChanged)
        var edit = TrainerEdit()
        edit.peakMeters = 90_000
        let edited = TrainerEngine.adjust(plan, history: history(plan, done: 1), today: later, now: now, trigger: .edited(edit))
        let firstWeek = TrainerEngine.adjust(plan, history: history(plan, done: 0), today: monday.adding(days: 2), now: now, trigger: .edited(edit))

        #expect(edited.weeks.map(\.start).min() == plan.weeks.map(\.start).min())
        #expect([light, request, edited, firstWeek].allSatisfy { PlanBadges.blockKey($0) == key })
    }

    @Test func strengthBadgeIgnoresWeeksBeforeTheStrengthPlan() {
        let sessions = [TrainerStrengthSession(weekday: 2, group: .core, legLoad: .light, name: "Core")]
        let strength = PlanStrengthSchedule(mfit: [], plan: StrengthPlan(objective: .strength, sessions: sessions, start: monday.adding(days: 35), validity: .weeks(20), builder: .trainer))
        let done = history(plan, done: 1)
        let gym = TrainerHistory(runs: done.runs, strength: (0..<6).map { TrainerStrengthDone(activityId: Int64(100 + $0), day: monday.adding(days: $0 * 7 + 1), name: "Força", seconds: 2_400) })
        let board = PlanBadges.board(plan: plan, history: gym, strength: strength, records: [], stored: [], today: monday.adding(days: 42))

        #expect(board.badges.filter { $0.kind == .strength }.allSatisfy { $0.earned == nil })
        #expect(board.badges.first { $0.kind == .strength }?.progress?.done == 1)
    }

    private var finishId: String { "planDone-" + (plan.firstDay?.iso ?? "") }

    private func ledger(_ scores: [Int], counted: Bool = true) -> [PlanStreakWeek] {
        zip(plan.weeks.sorted { $0.start < $1.start }, scores).map { PlanStreakWeek(start: $0.start, counted: counted, score: $1) }
    }

    private func badges(_ stored: [PlanStreakWeek], today: Day? = nil, plan other: TrainerPlan? = nil, runs: TrainerHistory = TrainerHistory(runs: [])) -> [String: PlanBadge] {
        let day = today ?? monday
        let board = PlanBadges.board(plan: other ?? plan, history: runs, strength: .none, records: [], stored: [], storedWeeks: stored, today: day)
        return Dictionary(uniqueKeysWithValues: board.badges.map { ($0.id, $0) })
    }

    @Test func fourWeeksInARowEarnTheStreakBadge() throws {
        let result = badges(ledger([80, 80, 80, 80, 80]))
        #expect(result["planStreak-4"]?.earned?.day == plan.weeks.map(\.start).sorted()[3].adding(days: 6))
        #expect(result["planStreak-8"]?.progress?.done == 5)

        var broken = ledger([80, 80, 80, 80, 80])
        broken[2] = PlanStreakWeek(start: broken[2].start, counted: false, score: 80)
        #expect(badges(broken)["planStreak-4"]?.earned == nil)
        #expect(badges(broken)["planStreak-4"]?.progress?.done == 2)
    }

    @Test func weekScoresEarnTheirBadges() {
        let steady = badges(ledger([84, 85, 86, 87, 88]))
        #expect(steady["weekScore-90"]?.earned == nil)
        #expect(steady["weekScore-90"]?.bestScore == 88)
        #expect(steady["weekScore-85x4"]?.earned != nil)
        let great = badges(ledger([91, 60]))
        #expect(great["weekScore-90"]?.earned?.day == plan.weeks.map(\.start).min()?.adding(days: 6))
        #expect(great["weekScore-85x4"]?.progress?.done == 0)
    }

    @Test func planIsDoneOnlyAtTheEndWithMostOfTheVolume() throws {
        let last = try #require(plan.target.date ?? plan.lastDay)
        let full = history(plan, done: 1)
        #expect(badges([], today: last, runs: full)[finishId]?.isOpen == true)
        #expect(badges([], today: last.adding(days: 1), runs: full)[finishId]?.earned?.day == last)
        let skipped = badges([], today: last.adding(days: 1))[finishId]
        #expect(skipped?.earned == nil && skipped?.isOpen == false)

        var stopped = plan
        stopped.endedOn = last.adding(days: -30)
        let early = badges([], today: last.adding(days: 1), plan: stopped, runs: full)[finishId]
        #expect(early?.earned == nil && early?.isOpen == false)
    }

    @Test func badgesWithoutEnoughWeeksLeftClose() throws {
        var stopped = plan
        stopped.endedOn = monday.adding(days: 13)
        let result = badges([], today: monday.adding(days: 20), plan: stopped)
        #expect(result["planStreak-4"]?.isOpen == false)
        #expect(result["weekScore-90"]?.isOpen == false)
        #expect(result["weekScore-85x4"]?.isOpen == false)
    }
}
