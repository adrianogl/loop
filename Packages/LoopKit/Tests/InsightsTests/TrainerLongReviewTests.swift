import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerLongReviewTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var halfMarathon: TrainerTarget {
        TrainerTarget(kind: .race, name: "Meia maratona", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
    }

    private func run(_ id: Int64, _ day: Day, km: Double, pace: Double = 335, kind: RunKind = .long, fadeKm: Int? = nil, pauses: Int? = nil) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * pace, kind: kind, fadeKm: fadeKm, pauses: pauses)
    }

    private func history(extra: [TrainerRun] = []) -> TrainerHistory {
        var runs: [TrainerRun] = []
        for week in 1...4 {
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            runs.append(run(base + 1, start, km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 2, start.adding(days: 1), km: 10, pace: 262, kind: .tempo))
            runs.append(run(base + 3, start.adding(days: 2), km: 8, pace: 340, kind: .easy))
            runs.append(run(base + 4, start.adding(days: 5), km: Double(18 - week), pace: 335, kind: .long))
        }
        return TrainerHistory(runs: runs + extra, predictions: [10_000: 2_580, 5_000: 1_230])
    }

    private func plan(mode: TrainerLongMode = .blocks) -> TrainerPlan {
        var created = TrainerEngine.create(
            target: halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: history(),
            today: monday, now: now, longMode: mode
        )
        created.longStage = 1
        return created
    }

    private func long(_ plan: TrainerPlan, week: Int, id: Int64, fadeKm: Int? = nil, analyzed: Bool = true) -> TrainerRun {
        let workout = plan.workouts.first { $0.day == monday.adding(days: 5 + 7 * week) }!
        return run(id, workout.day, km: workout.totalMeters / 1_000, fadeKm: fadeKm, pauses: analyzed ? TrainerEngine.plannedPauses(of: workout) : nil)
    }

    private func twoClosedWeeks(mode: TrainerLongMode = .blocks) -> (plan: TrainerPlan, first: TrainerRun, second: TrainerRun) {
        let start = plan(mode: mode)
        let faded = long(start, week: 0, id: 901, fadeKm: 14)
        let afterFirst = TrainerEngine.adjust(start, history: history(extra: [faded]), today: monday.adding(days: 6), now: now, trigger: .weekEnded(1))
        let second = long(afterFirst, week: 1, id: 902)
        var afterSecond = TrainerEngine.adjust(
            afterFirst, history: history(extra: [faded, second]), today: monday.adding(days: 13), now: now, trigger: .weekEnded(2)
        )
        afterSecond.rulesVersion = 3
        return (afterSecond, faded, second)
    }

    @Test func fadeThatNoLongerCountsAdvancesTheStage() throws {
        let (stale, faded, second) = twoClosedWeeks()
        #expect(stale.longStage == 1)
        #expect(stale.longStageStreak == 1)

        var fixed = faded
        fixed.fadeKm = nil
        let refreshed = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [fixed, second]), today: monday.adding(days: 16), now: now))

        #expect(refreshed.longStage == 2)
        #expect(refreshed.longStageStreak == 0)
        #expect(refreshed.longStageMisses == 0)
        #expect(refreshed.versions.last?.summary.hasPrefix("Etapa do longão revista") == true)
        let next = try #require(refreshed.workouts.first { $0.kind == .long && $0.day > monday.adding(days: 16) })
        #expect(TrainerEngine.blockSizes(of: next).count == 4)
    }

    @Test func longRunWithoutAnalysisKeepsTheSavedClosing() throws {
        let (stale, faded, second) = twoClosedWeeks()
        var outside = faded
        outside.fadeKm = nil
        outside.pauses = nil

        let refreshed = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [outside, second]), today: monday.adding(days: 16), now: now))

        #expect(refreshed.longStage == 1)
        #expect(refreshed.longStageStreak == 1)
        #expect(refreshed.versions.last?.summary.hasPrefix("Etapa do longão revista") == false)
    }

    @Test func sameResultKeepsTheRulesRefreshText() throws {
        let (stale, faded, second) = twoClosedWeeks()

        let refreshed = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [faded, second]), today: monday.adding(days: 16), now: now))

        #expect(refreshed.longStage == 1)
        #expect(refreshed.longStageStreak == 1)
        #expect(refreshed.versions.last?.summary == TrainerEngineText.rulesRefreshed)
    }

    @Test func continuousModeIsNotReviewed() throws {
        let (stale, faded, second) = twoClosedWeeks(mode: .continuous)
        var fixed = faded
        fixed.fadeKm = nil

        let refreshed = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [fixed, second]), today: monday.adding(days: 16), now: now))

        #expect(refreshed.longMode == .continuous)
        #expect(refreshed.longStage == stale.longStage)
        #expect(refreshed.longStageStreak == stale.longStageStreak)
    }

    @Test func reviewStartsAfterTheLastModeChange() throws {
        let (closedPlan, faded, second) = twoClosedWeeks()
        var toggledTwice = TrainerEngine.adjust(closedPlan, history: history(extra: [faded, second]), today: monday.adding(days: 15), now: now, trigger: .longModeChanged)
        toggledTwice = TrainerEngine.adjust(toggledTwice, history: history(extra: [faded, second]), today: monday.adding(days: 15), now: now, trigger: .longModeChanged)
        toggledTwice.rulesVersion = 3
        var fixed = faded
        fixed.fadeKm = nil

        let refreshed = try #require(TrainerEngine.refreshingRules(toggledTwice, history: history(extra: [fixed, second]), today: monday.adding(days: 16), now: now))

        #expect(refreshed.longStage == toggledTwice.longStage)
        #expect(refreshed.longStageStreak == 0)
    }

    @Test func currentWeekAlreadyClosedStaysInTheReview() throws {
        let (stale, faded, second) = twoClosedWeeks()
        let sunday = monday.adding(days: 13)

        let unchanged = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [faded, second]), today: sunday, now: now))
        #expect(unchanged.longStage == 1)
        #expect(unchanged.longStageStreak == 1)

        var fixed = faded
        fixed.fadeKm = nil
        let reviewed = try #require(TrainerEngine.refreshingRules(stale, history: history(extra: [fixed, second]), today: sunday, now: now))
        #expect(reviewed.longStage == 2)
        #expect(reviewed.longStageStreak == 0)
    }

    @Test func weekNotYetClosedIsLeftForItsClosing() throws {
        let start = plan()
        let faded = long(start, week: 0, id: 901, fadeKm: 14)
        var afterFirst = TrainerEngine.adjust(start, history: history(extra: [faded]), today: monday.adding(days: 6), now: now, trigger: .weekEnded(1))
        afterFirst.rulesVersion = 3
        let pending = long(afterFirst, week: 1, id: 902)
        var fixed = faded
        fixed.fadeKm = nil

        let refreshed = try #require(TrainerEngine.refreshingRules(afterFirst, history: history(extra: [fixed, pending]), today: monday.adding(days: 15), now: now))

        #expect(refreshed.longStage == 1)
        #expect(refreshed.longStageStreak == 1)
        #expect(refreshed.longStageMisses == 0)
        #expect(!refreshed.processedActivityIds.contains(902))
    }
}
