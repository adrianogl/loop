import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerCyclePartialTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)

    private struct Scenario {
        var share = 1.0
        var readiness: (Int) -> Int? = { _ in 70 }
        var prediction: (Int) -> Double = { 2_460 - Double($0) }
        var onTarget = true
        var drift = 3.0
        var fade: Int?
    }

    private func plan(_ focus: TrainerFocus = .performance, weeks: Int = 12, reference: Double? = 10_000, emphasis: TrainerEmphasis? = nil) -> TrainerPlan {
        let settings = TrainerCycleSettings(
            focus: focus, referenceMeters: reference, weeks: weeks, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000, emphasis: emphasis
        )
        let volumes = TrainerEngine.cycleSuggestedVolumes(focus: focus, weeks: weeks, normalMeters: 72_000, comfortableMeters: 95_000, runs: 6)
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: TrainerEngineText.focusName(focus), cycle: settings), structure: TrainerEngine.suggestedStructure(days),
            strength: [], history: TrainerHistory(runs: []), today: start, now: now, startMeters: volumes.start, peakMeters: volumes.peak,
            dayPreference: days, paceOverrides: [.easy: 300, .long: 300, .threshold: 250]
        )
    }

    private func running(_ plan: TrainerPlan, weeks: Int, _ scenario: Scenario = Scenario()) -> (plan: TrainerPlan, history: TrainerHistory) {
        var current = plan
        var history = TrainerHistory(runs: [])
        var id: Int64 = 1
        for number in 1...weeks {
            guard let week = current.weeks.first(where: { week in !current.versions.contains { $0.trigger == .weekEnded(week.index) } }) else { break }
            let end = week.start.adding(days: 6)
            history.predictionSeries[week.start] = [10_000: scenario.prediction(number)]
            for offset in 0..<7 { history.readiness[week.start.adding(days: offset)] = scenario.readiness(number) }
            for workout in current.workouts where workout.day >= week.start && workout.day <= end && workout.totalMeters > 0 {
                let meters = workout.totalMeters * scenario.share
                var run = TrainerRun(
                    activityId: id, day: workout.day, meters: meters, seconds: meters / 1_000 * (workout.paceLow ?? 300), kind: runKind(workout.kind), pauses: 0
                )
                run.averageHeartRate = 150
                if workout.kind != .easy {
                    run.activeTotal = 4
                    run.activeOnTarget = scenario.onTarget ? 4 : 1
                    run.driftPercent = scenario.drift
                    run.fadeKm = scenario.fade
                }
                if [.threshold, .vo2max].contains(workout.kind) {
                    run.blocksPaceSeconds = workout.paceLow
                    run.blocksHeartRate = 168 - Double(number)
                }
                history.runs.append(run)
                id += 1
            }
            current = TrainerEngine.adjust(current, history: history, today: end.adding(days: 1), now: now, trigger: .weekEnded(week.index))
        }
        return (current, history)
    }

    private func partial(_ value: (plan: TrainerPlan, history: TrainerHistory), week: Int, today: Day? = nil) -> TrainerCyclePartial? {
        TrainerEngine.cyclePartial(value.plan, week: start.adding(days: (week - 1) * 7), history: value.history, today: today ?? start.adding(days: week * 7))
    }

    @Test func onlyTheFourthWeeksHaveAPartial() {
        for weeks in TrainerEngine.cycleLengths {
            #expect((1...weeks).filter { TrainerEngine.isPartialWeek($0, of: weeks) } == Array(stride(from: 4, to: weeks, by: 4)))
        }
        let done = running(plan(), weeks: 5)
        #expect(partial(done, week: 3) == nil)
        #expect(partial(done, week: 5) == nil)
        #expect(partial(done, week: 4) != nil)
        #expect(partial(running(plan(), weeks: 3), week: 4) == nil)
    }

    @Test func theFirstBlockOnTrack() throws {
        let value = try #require(partial(running(plan(), weeks: 4), week: 4))

        #expect(value.volumeShare >= 0.99)
        #expect(value.quality == TrainerCycleCount(done: 8, total: 8), "\(value.quality)")
        #expect(value.runs == TrainerCycleCount(done: 24, total: 24))
        #expect(value.thresholdHeartRate == TrainerCycleTrend(before: 167, now: 164))
        #expect(value.readiness?.change == 0)
        #expect(value.suggestion == nil)
        #expect(value.nextReviewWeek == 8)
        #expect(!value.isNextReviewComplete)
    }

    @Test func lowVolumeWithLowerReadinessSuggestsALowerPeak() throws {
        let done = running(plan(), weeks: 8, Scenario(share: 0.85, readiness: { $0 <= 4 ? 72 : 66 }))
        let value = try #require(partial(done, week: 8))

        #expect(value.suggestion == .peak(from: 85_000, to: 76_000))
        #expect(value.startWeek == 9)
        #expect(value.isNextReviewComplete)
        let applied = TrainerEngine.deciding(
            done.plan, week: value.week, suggestion: value.suggestion!, accepted: true, history: done.history, today: start.adding(days: 56), now: now
        )
        #expect(applied.peakMeters == 76_000)
        #expect(applied.ownWeeks.filter { $0.index > 8 }.map(\.targetMeters).max() == 76_000)
        #expect(applied.ownWeeks.filter { $0.index <= 8 } == done.plan.ownWeeks.filter { $0.index <= 8 })
        #expect(applied.weekCount == 12)
        #expect(TrainerEngine.cyclePartial(applied, week: value.week, history: done.history, today: start.adding(days: 56))?.suggestion == nil)
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(applied))
        #expect(decoded.cycleChoices == applied.cycleChoices)
        #expect(decoded.cycleChoices.first?.from == start.adding(days: 56))
    }

    @Test func acceptingAfterTheNextRunWaitsForTheFollowingWeek() throws {
        var done = running(plan(), weeks: 4, Scenario(share: 0.6))
        let monday = start.adding(days: 28)
        done.history.runs.append(TrainerRun(activityId: 9_000, day: monday, meters: 10_000, seconds: 3_000, kind: .easy))
        let value = try #require(partial(done, week: 4, today: monday))
        let suggestion = try #require(value.suggestion)
        let applied = TrainerEngine.deciding(done.plan, week: value.week, suggestion: suggestion, accepted: true, history: done.history, today: monday, now: now)

        #expect(value.startWeek == 6)
        #expect(applied.workouts.filter { $0.day < monday.adding(days: 7) } == done.plan.workouts.filter { $0.day < monday.adding(days: 7) })
        #expect(applied.cycleChoices.first?.from == monday.adding(days: 7))
    }

    @Test func acceptingOnTheSaturdayOfTheCloseStartsOnMonday() throws {
        let done = running(plan(), weeks: 4, Scenario(share: 0.6))
        let saturday = start.adding(days: 26)
        let value = try #require(partial(done, week: 4, today: saturday))
        let applied = TrainerEngine.deciding(
            done.plan, week: value.week, suggestion: try #require(value.suggestion), accepted: true, history: done.history, today: saturday, now: now
        )
        let monday = start.adding(days: 28)

        #expect(value.startWeek == 5)
        #expect(applied.workouts.filter { $0.day < monday } == done.plan.workouts.filter { $0.day < monday })
        #expect(applied.peakMeters == 76_000)
        #expect(applied.ownWeeks.map(\.index) == Array(1...12))
        let after = TrainerEngine.adjust(applied, history: done.history, today: monday.adding(days: 7), now: now, trigger: .weekEnded(5))
        #expect(after.ownWeeks.filter { $0.index > 5 }.allSatisfy { $0.targetMeters <= 76_000 })
        #expect(after.cycleChoices == applied.cycleChoices)
    }

    @Test func keepingChangesOnlyTheChoice() throws {
        let done = running(plan(), weeks: 4, Scenario(share: 0.6))
        let value = try #require(partial(done, week: 4))
        let kept = TrainerEngine.deciding(
            done.plan, week: value.week, suggestion: try #require(value.suggestion), accepted: false, history: done.history, today: start.adding(days: 28), now: now
        )

        #expect(kept.workouts == done.plan.workouts)
        #expect(kept.peakMeters == done.plan.peakMeters)
        #expect(kept.cycleChoices.first?.accepted == false)
    }

    @Test func aStalledSpeedCycleSuggestsPerformance() throws {
        let done = running(plan(.speed, weeks: 12, reference: nil), weeks: 8, Scenario(prediction: { $0 <= 4 ? 2_460 - Double($0) : 2_456 }))
        let value = try #require(partial(done, week: 8))
        let today = start.adding(days: 56)

        #expect(value.suggestion == .focus(from: .speed, to: .performance), "\(value)")
        #expect(partial(done, week: 4)?.suggestion == nil)
        let changed = TrainerEngine.deciding(done.plan, week: value.week, suggestion: value.suggestion!, accepted: true, history: done.history, today: today, now: now)
        #expect(changed.cycle?.focus == .performance)
        #expect(changed.target.name == "Performance")
        #expect(changed.weekCount == 12)
        #expect(changed.ownWeeks.filter { $0.index > 8 }.allSatisfy { $0.cycle?.focus == .performance })
        #expect(changed.ownWeeks.filter { $0.index <= 8 }.allSatisfy { $0.cycle?.focus == .speed })
        #expect(changed.ownWeeks.map(\.targetMeters).max() == done.plan.ownWeeks.map(\.targetMeters).max())
    }

    @Test func theRenewalSuggestsPerformance() throws {
        let done = running(plan(.volume, reference: nil), weeks: 12)
        let today = start.adding(days: 84)
        let suggestion = try #require(TrainerEngine.renewalSuggestion(done.plan))
        let changed = TrainerEngine.deciding(done.plan, week: today, suggestion: suggestion, accepted: true, history: done.history, today: today, now: now)

        #expect(done.plan.cycle?.focus == .volume)
        #expect(suggestion == .focus(from: .volume, to: .performance))
        #expect(changed.cycle?.focus == .performance)
        #expect(changed.cycleNumber == 2)
        #expect(changed.firstDay == today)
        #expect(changed.ownWeeks.allSatisfy { $0.cycle?.focus == .performance })
        #expect(TrainerEngine.renewalSuggestion(changed) == nil)
        #expect(TrainerEngine.renewalSuggestion(running(plan(), weeks: 12).plan) == nil)
    }

    @Test func theEmphasisGoesToWhatImprovedLess() throws {
        let done = running(plan(), weeks: 12)
        let record = try #require(done.plan.cycleRecords.first)

        #expect(record.emphasis == .long)
        #expect(done.plan.cycle?.emphasis == .threshold || done.plan.cycle?.emphasis == .vo2)
        #expect(done.plan.cycle?.emphasisCause != nil)
        #expect((done.plan.peakMeters == 85_000) == (done.plan.cycle?.emphasis == .vo2))
    }

    @Test func missedRunsKeepTheEmphasisOnTheLongRun() {
        let done = running(plan(), weeks: 12, Scenario(share: 0.8))

        #expect(done.plan.cycle?.emphasis == .long)
        #expect(done.plan.cycle?.emphasisCause == .regularity)
    }

    @Test func withoutProgressThePeakStaysAndTheEmphasisChanges() {
        let done = running(plan(), weeks: 12, Scenario(prediction: { 2_400 + Double($0) }))

        #expect(done.plan.cycleRecords.first?.verdict == .keep, "\(String(describing: done.plan.cycleRecords.first))")
        #expect(done.plan.peakMeters == 85_000)
        #expect(done.plan.cycle?.emphasis != .long)
    }

    @Test func theLongRunClimbsOnlyWhenItGoesWell() {
        func finishes(_ scenario: Scenario, reference: Double = 21_097.5) -> [TrainerLongFinish] {
            running(plan(weeks: 16, reference: reference), weeks: 15, scenario).plan.workouts.sorted { $0.day < $1.day }
                .compactMap { TrainerEngine.strongLong($0)?.finish }
        }

        #expect(finishes(Scenario()) == [.progressive, .fastFinish, .marathonBlocks, .marathonBlocks])
        #expect(finishes(Scenario(drift: 7)) == Array(repeating: .progressive, count: 4))
        #expect(finishes(Scenario(onTarget: false)) == Array(repeating: .progressive, count: 4))
        #expect(finishes(Scenario(), reference: 5_000) == [.progressive, .fastFinish, .fastFinish, .fastFinish])
    }

    @Test func twoBadLongRunsGoBackOneStep() {
        var current = plan(weeks: 16, reference: 21_097.5)
        current.longFinish = .fastFinish
        let done = running(current, weeks: 8, Scenario(onTarget: false)).plan

        #expect(done.longFinish == .progressive)
        #expect(done.longFinishMisses == 0)
    }

    @Test func plansSavedBeforeTheNewFieldsStillOpen() throws {
        var data = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(plan())) as? [String: Any])
        #expect(data["cycleChoices"] == nil)
        data["longFinish"] = nil
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONSerialization.data(withJSONObject: data))

        #expect(decoded.cycleChoices.isEmpty)
        #expect(decoded.cycle?.emphasis == nil)
        #expect(decoded.workouts == plan().workouts)
    }

    @Test func anUnknownFocusOpensAsPerformance() throws {
        let decoded = try JSONDecoder().decode([TrainerFocus].self, from: Data(#"["future","speed","endurance"]"#.utf8))
        #expect(decoded == [.performance, .speed, .endurance])
    }
}
