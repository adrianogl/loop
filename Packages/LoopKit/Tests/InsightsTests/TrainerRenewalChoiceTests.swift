import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerRenewalChoiceTests {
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
        var skips: (Int, Int) -> Bool = { _, _ in false }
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
            for workout in current.workouts where workout.day >= week.start && workout.day <= end && workout.totalMeters > 0
                && !scenario.skips(number, week.start.days(until: workout.day) + 1) {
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

    private var cycleEnd: Day { start.adding(days: 84) }

    private func easing(_ share: Double = 0.6) -> (plan: TrainerPlan, history: TrainerHistory) { running(plan(), weeks: 12, Scenario(share: share)) }

    private var missing: (plan: TrainerPlan, history: TrainerHistory) {
        running(plan(), weeks: 12, Scenario(skips: { week, weekday in weekday == 1 && week > 1 }))
    }

    private func choosing(_ option: TrainerRenewalOption, _ value: (plan: TrainerPlan, history: TrainerHistory), today: Day? = nil) -> TrainerPlan {
        TrainerEngine.choosingRenewal(value.plan, option: option, history: value.history, today: today ?? cycleEnd, now: now)
    }

    private func undoing(_ plan: TrainerPlan, _ history: TrainerHistory, today: Day? = nil) -> TrainerPlan {
        TrainerEngine.undoingRenewalChoice(plan, history: history, today: today ?? cycleEnd, now: now)
    }

    private func upcoming(_ plan: TrainerPlan, from day: Day) -> [String] {
        plan.workouts.filter { $0.day >= day }.map { "\($0.day.iso) \($0.kind.rawValue) \(Int($0.totalMeters))" }
    }

    private func closing(_ plan: TrainerPlan, _ history: TrainerHistory, week: Day) -> (plan: TrainerPlan, history: TrainerHistory) {
        var history = history
        for workout in plan.workouts where workout.day.isoWeekStart == week && workout.totalMeters > 0 {
            history.runs.append(TrainerRun(
                activityId: Int64(100_000 + start.days(until: workout.day)), day: workout.day, meters: workout.totalMeters, seconds: workout.totalMeters * 0.3, kind: .easy
            ))
        }
        let index = plan.weeks.first { $0.start == week }?.index ?? 0
        return (TrainerEngine.adjust(plan, history: history, today: week.adding(days: 7), now: now, trigger: .weekEnded(index)), history)
    }

    @Test func missingRunsOffersOneRunLess() throws {
        let done = missing
        let record = try #require(done.plan.cycleRecords.last)
        #expect(record.verdict == .keep)
        #expect(record.missedRuns == TrainerMissedRuns(done: 61, total: 72, needed: 65))
        #expect(record.reason.contains("porque faltaram corridas"))
        guard case .fewerRuns(let fewer)? = TrainerEngine.renewalOffer(done.plan, history: done.history, today: cycleEnd) else {
            Issue.record("sem oferta")
            return
        }
        #expect(fewer.runs == 5)
        #expect(done.plan.structure[fewer.weekday] == .easy)
        let applied = choosing(.fewerRuns, done)
        #expect(applied.structure[fewer.weekday] == .off)
        #expect(applied.structure.filter { $0.key != fewer.weekday } == done.plan.structure.filter { $0.key != fewer.weekday })
        #expect(applied.dayPreference.runs == 5)
        #expect(applied.dayPreference.offDays.contains(fewer.weekday))
        #expect(applied.peakMeters == fewer.peakMeters)
        #expect(TrainerEngine.possiblePeak(structure: applied.structure, peakMeters: fewer.peakMeters, paces: applied.paces, target: applied.target) == fewer.peakMeters)
        #expect(applied.firstDay == done.plan.firstDay)
        #expect(applied.workouts.filter { $0.day < cycleEnd } == done.plan.workouts.filter { $0.day < cycleEnd })
        for week in applied.ownWeeks {
            let runs = applied.workouts.filter { $0.day.isoWeekStart == week.start && $0.kind != .off }
            #expect(runs.count == 5)
            #expect(runs.filter { [.threshold, .vo2max, .long].contains($0.kind) }.count == 3)
            #expect(runs.filter { $0.kind == .easy }.allSatisfy { $0.totalMeters <= 16_000 })
        }
        #expect(TrainerEngine.renewalOffer(applied, history: done.history, today: cycleEnd) == nil)
        let undone = undoing(applied, done.history)
        #expect(undone.structure == done.plan.structure)
        #expect(undone.dayPreference == done.plan.dayPreference)
        #expect(undone.startMeters == done.plan.startMeters)
        #expect(undone.peakMeters == done.plan.peakMeters)
        #expect(upcoming(undone, from: cycleEnd) == upcoming(done.plan, from: cycleEnd))
        #expect(TrainerEngine.renewalOffer(undone, history: done.history, today: cycleEnd) != nil)
    }

    @Test func fewerRunsNeedsMissingRunsAndFourRuns() {
        let complete = running(plan(), weeks: 12, Scenario(prediction: { _ in 2_460 }))
        #expect(complete.plan.cycleRecords.last?.verdict == .keep)
        #expect(complete.plan.cycleRecords.last?.missedRuns == nil)
        #expect(TrainerEngine.renewalOffer(complete.plan, history: complete.history, today: cycleEnd) == nil)
        var three = missing
        three.plan.structure = [1: .off, 2: .threshold, 3: .off, 4: .easy, 5: .off, 6: .long, 7: .off]
        #expect(TrainerEngine.renewalOffer(three.plan, history: three.history, today: cycleEnd) == nil)
        three.plan.structure[1] = .easy
        #expect(TrainerEngine.renewalOffer(three.plan, history: three.history, today: cycleEnd) != nil)
        three.plan.structure = [1: .vo2max, 2: .off, 3: .threshold, 4: .optionalEasy, 5: .off, 6: .long, 7: .off]
        #expect(TrainerEngine.renewalOffer(three.plan, history: three.history, today: cycleEnd) == nil)
    }

    @Test func theEasyWeekComesBeforeTheCycle() throws {
        let done = easing()
        let light = TrainerEngine.roundKilometers((done.plan.startMeters ?? 0) * TrainerEngineConstants.recoveryVolumeShare)
        #expect(TrainerEngine.renewalOffer(done.plan, history: done.history, today: cycleEnd)
            == .easyWeek(TrainerEasyWeekOffer(meters: light, cycleStart: cycleEnd.adding(days: 7), keptPeakMeters: 85_000)))
        let applied = choosing(.easyWeek, done)
        let easy = try #require(applied.weeks.first { $0.start == cycleEnd })

        #expect(easy.easyOnly)
        #expect(easy.number == nil)
        #expect(easy.targetMeters == light)
        #expect(abs(easy.plannedMeters - light) <= 2_000)
        #expect(applied.workouts.filter { $0.day.isoWeekStart == cycleEnd }.allSatisfy { [.easy, .off].contains($0.kind) })
        #expect(applied.firstDay == cycleEnd.adding(days: 7))
        #expect(applied.weekCount == 12)
        #expect(applied.ownWeeks.map(\.targetMeters) == done.plan.ownWeeks.map(\.targetMeters))
        #expect(Set(applied.weeks.map(\.index)).count == applied.weeks.count)
        #expect(Set(applied.weeks.map(\.start)).count == applied.weeks.count)
        #expect(Set(applied.workouts.map(\.day)).count == applied.workouts.count)
        #expect(applied.workouts.filter { $0.day < cycleEnd } == done.plan.workouts.filter { $0.day < cycleEnd })
        #expect(TrainerEngine.pendingTriggers(applied, history: done.history, today: cycleEnd).isEmpty)
        #expect(TrainerEngine.cyclePartial(applied, week: cycleEnd, history: done.history, today: cycleEnd.adding(days: 7)) == nil)
        #expect(TrainerEngine.renewedCycleReview(applied, history: done.history, today: cycleEnd)?.weeks.count == 12)
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(applied))
        #expect(decoded.renewalChoice == applied.renewalChoice)
        #expect(decoded.weeks == applied.weeks)
        #expect(decoded.cycleRecords == applied.cycleRecords)

        let undone = undoing(applied, done.history)
        #expect(undone.weeks.map(\.index) == done.plan.weeks.map(\.index))
        #expect(undone.weeks.map(\.start) == done.plan.weeks.map(\.start))
        #expect(upcoming(undone, from: cycleEnd) == upcoming(done.plan, from: cycleEnd))
        #expect(undone.renewalChoice == nil)
        #expect(TrainerEngine.pendingTriggers(undone, history: done.history, today: cycleEnd).isEmpty)
    }

    @Test func theEasyWeekStaysOutOfTheCycle() throws {
        let done = easing()
        let applied = choosing(.easyWeek, done)
        var current = closing(applied, done.history, week: cycleEnd)
        #expect(current.plan.versions.last?.summary.contains("Cumpriu") == false)
        #expect(!TrainerEngine.canUndoRenewalChoice(current.plan, history: current.history, today: cycleEnd.adding(days: 6)))
        for week in 1...4 { current = closing(current.plan, current.history, week: cycleEnd.adding(days: week * 7)) }
        let partial = try #require(TrainerEngine.cyclePartial(
            current.plan, week: cycleEnd.adding(days: 28), history: current.history, today: cycleEnd.adding(days: 35)
        ))
        #expect(partial.number == 4)
        #expect(partial.runs == TrainerCycleCount(done: 24, total: 24))
        for week in 5...12 { current = closing(current.plan, current.history, week: cycleEnd.adding(days: week * 7)) }
        #expect(current.plan.cycleNumber == 3)
        #expect(current.plan.cycleRecords.last?.first == cycleEnd.adding(days: 7))
        #expect(current.plan.cycleRecords.last?.last == cycleEnd.adding(days: 90))
        #expect(Set(current.plan.weeks.map(\.index)).count == current.plan.weeks.count)
        #expect(TrainerEngine.currentRenewalChoice(current.plan) == nil)
    }

    @Test func undoingInTheMiddleOfTheEasyWeekKeepsWhatWasRun() {
        let done = easing()
        let applied = choosing(.easyWeek, done, today: cycleEnd.adding(days: -2))
        var history = done.history
        history.runs.append(TrainerRun(activityId: 90_000, day: cycleEnd, meters: 8_000, seconds: 2_400, kind: .easy))
        let wednesday = cycleEnd.adding(days: 2)
        #expect(TrainerEngine.canUndoRenewalChoice(applied, history: history, today: wednesday))
        let undone = undoing(applied, history, today: wednesday)

        #expect(undone.firstDay == cycleEnd)
        #expect(undone.workouts.filter { $0.day < wednesday } == applied.workouts.filter { $0.day < wednesday })
        #expect(upcoming(undone, from: wednesday) == upcoming(done.plan, from: wednesday))
        #expect(Set(undone.workouts.map(\.day)).count == undone.workouts.count)
    }

    @Test func keepingThePeakAfterAReductionCanBeUndone() {
        let done = easing()
        #expect(done.plan.peakMeters == 76_000)
        let kept = choosing(.keepPeak, done)
        #expect(kept.peakMeters == 85_000)
        #expect(kept.startMeters == 72_000)
        let undone = undoing(kept, done.history)
        #expect(undone.peakMeters == 76_000)
        #expect(undone.startMeters == done.plan.startMeters)
        #expect(upcoming(undone, from: cycleEnd) == upcoming(done.plan, from: cycleEnd))
    }

    @Test func startingNowOnlyKeepsTheChoice() {
        let done = easing()
        var chosen = choosing(.startNow, done)
        #expect(chosen.renewalChoice?.option == .startNow)
        #expect(TrainerEngine.renewalOffer(chosen, history: done.history, today: cycleEnd) == nil)
        #expect(undoing(chosen, done.history) == done.plan)
        chosen.renewalChoice = nil
        #expect(chosen == done.plan)
    }

    @Test func nothingIsOfferedAfterTheFirstRun() {
        let done = easing()
        var history = done.history
        history.runs.append(TrainerRun(activityId: 90_000, day: cycleEnd, meters: 8_000, seconds: 2_400, kind: .easy))
        #expect(TrainerEngine.renewalOffer(done.plan, history: history, today: cycleEnd) == nil)
        #expect(TrainerEngine.renewalOffer(done.plan, history: done.history, today: cycleEnd.adding(days: 1)) == nil)
        #expect(choosing(.easyWeek, (done.plan, history)) == done.plan)
        #expect(!TrainerEngine.canUndoRenewalChoice(choosing(.keepPeak, done), history: history, today: cycleEnd))
        #expect(choosing(.fewerRuns, done) == done.plan)
    }
}
