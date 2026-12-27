import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerCyclePlanTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)

    private func settings(
        _ focus: TrainerFocus = .performance, weeks: Int = 12, continuous: Bool = true, reference: Double? = 10_000, maximum: Double = 95_000
    ) -> TrainerCycleSettings {
        TrainerCycleSettings(
            focus: focus, referenceMeters: reference, weeks: weeks, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: maximum
        )
    }

    private func plan(
        _ settings: TrainerCycleSettings, start startMeters: Double = 72_000, peak: Double = 85_000, today: Day? = nil, from: Day? = nil,
        history: TrainerHistory = TrainerHistory(runs: [])
    ) -> TrainerPlan {
        TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: settings), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: history, today: today ?? start, now: now, startMeters: startMeters, peakMeters: peak, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: from
        )
    }

    private func kilometers(_ plan: TrainerPlan, _ value: (TrainerWeek) -> Double) -> [Int] {
        plan.ownWeeks.map { Int(value($0) / 1_000) }
    }

    private func running(_ plan: TrainerPlan, weeks: Int, share: Double = 1, slower: Double = 0) -> (plan: TrainerPlan, history: TrainerHistory) {
        var current = plan
        var history = TrainerHistory(runs: [])
        var id: Int64 = 1
        for _ in 0..<weeks {
            guard let week = current.weeks.first(where: { week in
                !current.versions.contains { $0.trigger == .weekEnded(week.index) }
            }) else { break }
            let end = week.start.adding(days: 6)
            history.predictionSeries[week.start] = [10_000: 2_460 - Double(id) * (slower == 0 ? 0.1 : -slower)]
            for workout in current.workouts where workout.day >= week.start && workout.day <= end && workout.totalMeters > 0 {
                let meters = workout.totalMeters * share
                history.runs.append(TrainerRun(
                    activityId: id, day: workout.day, meters: meters, seconds: meters / 1_000 * (workout.paceLow ?? 300), kind: runKind(workout.kind)
                ))
                id += 1
            }
            current = TrainerEngine.adjust(current, history: history, today: end.adding(days: 1), now: now, trigger: .weekEnded(week.index))
        }
        return (current, history)
    }

    @Test func performanceRaisesTheVolumeInSteps() {
        let plan = plan(settings())

        #expect(kilometers(plan, \.targetMeters) == [72, 72, 72, 58, 79, 79, 79, 63, 85, 85, 85, 68])
        #expect(kilometers(plan, \.longMeters) == [18, 19, 18, 14, 18, 19, 18, 14, 20, 21, 20, 15])
        #expect(plan.ownWeeks.map(\.phase) == Array(repeating: .base, count: 4) + Array(repeating: .build, count: 4) + Array(repeating: .specific, count: 4))
        #expect(plan.lastDay == start.adding(days: 83))
    }

    @Test func performanceSessionsFollowThePhase() {
        let summaries = TrainerEngine.cycleSummaries(plan(settings()))

        #expect(summaries.map(\.sessions.first) == [
            "Limiar 4 × 2 km", "Limiar 2 × 4 km", "Limiar 3 × 2 km", "Limiar 2 × 2 km", "Limiar 4 × 2 km", "Limiar 2 × 3 km", "Limiar 2 × 3 km",
            "Limiar 2 × 2 km", "Limiar 3 × 3 km", "Ritmo de 10 km 8 × 1 km", "Tempo 8 km", "Limiar 2 × 3 km",
        ])
        #expect(summaries.prefix(4).map { $0.sessions.last?.hasPrefix("Tiros curtos") } == [false, true, false, true])
        #expect(summaries.prefix(4).map { $0.sessions.last?.hasPrefix("Subidas 8 × 200 m") } == [true, false, true, false])
        #expect(summaries.dropFirst(4).allSatisfy { $0.sessions.last?.hasPrefix("VO2") == true })
        #expect(summaries.map(\.strongLong?.finish) == [nil, nil, .progressive, nil, nil, nil, .fastFinish, nil, nil, nil, .fastFinish, nil])
    }

    @Test func marathonGrowsTheLongAndAddsMarathonPace() throws {
        let marathon = plan(settings(reference: 42_195))
        let half = plan(settings(reference: 21_097.5))
        let summaries = TrainerEngine.cycleSummaries(marathon)

        #expect(kilometers(marathon, \.targetMeters) == kilometers(half, \.targetMeters))
        #expect(kilometers(marathon, \.longMeters).suffix(4) == [24, 28, 24, 18])
        #expect(marathon.ownWeeks.allSatisfy { $0.longMeters <= $0.skeletonMeters * 0.33 + 1 })
        #expect(summaries[9].sessions.first == "Ritmo de maratona 10 km")
        #expect(summaries[10].strongLong?.finish == .marathonBlocks || summaries[10].strongLong?.finish == .fastFinish)
        let session = try #require(marathon.workouts.first { $0.variant == .referencePace })
        let work = try #require(session.steps.first { $0.isMainWork })
        #expect(work.zone == 3)
        #expect(session.rationale.contains("no ritmo de maratona que o seu limiar indica, sem parar"))
        #expect(!session.steps.contains { $0.kind == .recovery })
    }

    @Test func marathonPaceShrinksInASmallWeek() {
        let small = TrainerEngine.cycleSummaries(plan(settings(reference: 42_195), start: 50_000, peak: 60_000))

        #expect(small[9].sessions.first == "Ritmo de maratona 7 km")
    }

    @Test func marathonBlocksUseFortyPercentOfTheLong() throws {
        let marathon = plan(settings(reference: 42_195))
        let week = marathon.ownWeeks[10]
        let strong = try #require(TrainerEngine.strongLong(week, weeks: marathon.weeks, long: TrainerLongPlan(finish: .marathonBlocks), today: week.start))

        #expect(strong == TrainerStrongLong(finish: .marathonBlocks, repeats: 2, meters: 4_000))
    }

    @Test func longerEasyRunsKeepTheMediumLongWithinSeventyFiveMinutes() throws {
        var target = TrainerTarget(kind: .text, name: "Ciclo", cycle: settings())
        target.allowsLongerEasyRuns = true
        let week = try #require(plan(settings()).ownWeeks.first { $0.index == 9 })
        let share = TrainerEngine.easyShare(
            week: week, weeks: [week], target: target, structure: TrainerEngine.suggestedStructure(days), history: TrainerHistory(runs: []), today: start,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230)
        )

        #expect((share.mediumLong ?? 0) <= 15_000)
        #expect(share.meters <= 18_000)
    }

    @Test func renewalSaysHowToFitTheNewPeak() throws {
        let closed = running(plan(settings(maximum: 110_000), start: 82_000, peak: 88_000), weeks: 12).plan
        let record = try #require(closed.cycleRecords.first)

        #expect(closed.peakMeters == 88_000)
        #expect(record.reason.contains("ligue Rodagens de até 90 min em Dias de corrida."))
    }

    @Test func everyWeekStaysCloseToItsVolume() {
        for focus in TrainerFocus.allCases {
            for weeks in TrainerEngine.cycleLengths {
                let plan = plan(settings(focus, weeks: weeks))
                for week in plan.ownWeeks where !week.isRecovery {
                    let easy = plan.workouts.filter { $0.kind == .easy && $0.day >= week.start && $0.day <= week.start.adding(days: 6) }
                    let easyAtLimit = !easy.isEmpty && easy.allSatisfy { $0.totalMeters == 15_000 }
                    #expect(
                        abs(week.plannedMeters - week.targetMeters) <= 1_000 || easyAtLimit && week.plannedMeters < week.targetMeters,
                        "\(focus) \(weeks) S\(week.index)"
                    )
                }
            }
        }
    }

    @Test func eachFocusKeepsItsStrongWorkouts() {
        func sessions(_ focus: TrainerFocus, weeks: Int) -> [Int] {
            TrainerEngine.cycleSummaries(plan(settings(focus, weeks: weeks))).map(\.sessions.count)
        }

        #expect(sessions(.volume, weeks: 12) == Array(repeating: 1, count: 12))
        #expect(sessions(.maintenance, weeks: 8) == Array(repeating: 1, count: 8))
        #expect(sessions(.comeback, weeks: 8) == [0, 0, 0, 0, 1, 1, 1, 1])
        let maintenance = TrainerEngine.cycleSummaries(plan(settings(.maintenance, weeks: 8))).compactMap(\.sessions.first)
        #expect(maintenance.map { String($0.prefix { $0 != " " }) } == ["Limiar", "Subidas", "Limiar", "VO2", "Limiar", "Subidas", "Limiar", "VO2"])
    }

    @Test func suggestedVolumesFollowTheFocus() {
        func volumes(_ focus: TrainerFocus, _ weeks: Int) -> [Double] {
            let value = TrainerEngine.cycleSuggestedVolumes(focus: focus, weeks: weeks, normalMeters: 72_000, comfortableMeters: 95_000, runs: 6)
            return [value.start, value.peak]
        }

        #expect(volumes(.performance, 12) == [72_000, 85_000])
        #expect(volumes(.volume, 12) == [72_000, 90_000])
        #expect(volumes(.maintenance, 8) == [72_000, 72_000])
        #expect(volumes(.comeback, 8) == [50_000, 58_000])
    }

    @Test func aMidweekStartAddsEntryDays() {
        let wednesday = start.adding(days: 2)
        let plan = plan(settings(), from: wednesday)
        let entry = plan.workouts.filter { $0.day < start.adding(days: 7) }

        #expect(plan.weeks.map(\.index) == Array(0...12))
        #expect(plan.weeks[0].number == nil)
        #expect(plan.weeks[1].start == start.adding(days: 7))
        #expect(entry.first?.day == wednesday)
        #expect(entry.allSatisfy { $0.kind == .easy || $0.kind == .off })
        #expect(entry.contains { $0.kind == .easy })
    }

    @Test func aFutureStartKeepsTheDate() {
        let monday = start.adding(days: 21)
        let plan = plan(settings(), from: monday)

        #expect(plan.firstDay == monday)
        #expect(plan.workouts.map(\.day).min() == monday)
        #expect(TrainerEngine.pendingTriggers(plan, history: TrainerHistory(runs: []), today: start).isEmpty)
    }

    @Test func aContinuousPlanRenewsWhenTheLastWeekCloses() throws {
        let closed = running(plan(settings()), weeks: 12)
        let renewed = closed.plan
        let record = try #require(renewed.cycleRecords.first)

        #expect(record.verdict == .increase)
        #expect(record.reason.contains("sobe de 85 km para 88 km"))
        #expect(renewed.cycleNumber == 2)
        #expect(renewed.startMeters == 77_000)
        #expect(renewed.peakMeters == 88_000)
        #expect(renewed.weekCount == 12)
        #expect(renewed.firstDay == start.adding(days: 84))
        #expect(renewed.weeks.filter { $0.index <= 0 }.compactMap(\.number) == Array(1...12))
        #expect(renewed.workouts.contains { $0.day == start.adding(days: 84) })
        #expect(TrainerEngine.pendingTriggers(renewed, history: closed.history, today: start.adding(days: 84)).isEmpty)
    }

    @Test func theThirdPerformanceCycleHoldsThePeak() {
        let renewed = running(plan(settings()), weeks: 36).plan

        #expect(renewed.cycleRecords.map(\.peakMeters) == [85_000, 88_000, 88_000])
        #expect(renewed.cycleNumber == 4)
        #expect(renewed.peakMeters == 88_000)
        #expect(renewed.weekCount == 12)
        #expect(Set(renewed.weeks.map(\.start)).count == renewed.weeks.count)
        #expect(Set(renewed.weeks.map(\.index)).count == renewed.weeks.count)
    }

    @Test func lowVolumeLowersThePeak() {
        let renewed = running(plan(settings()), weeks: 12, share: 0.6).plan

        #expect(renewed.cycleRecords.first?.verdict == .decrease)
        #expect(renewed.peakMeters == 76_000)
        #expect(renewed.startMeters == 64_000)
    }

    @Test func performanceNeedsProgressButVolumeDoesNot() {
        let performance = running(plan(settings()), weeks: 12, slower: 0.1).plan
        let volume = running(plan(settings(.volume), peak: 90_000), weeks: 12, slower: 0.1).plan

        #expect(performance.cycleRecords.first?.verdict == .keep)
        #expect(performance.peakMeters == 85_000)
        #expect(volume.cycleRecords.first?.verdict == .increase)
        #expect(volume.peakMeters == 95_000)
    }

    @Test func aPlanThatDoesNotRepeatEnds() {
        let closed = running(plan(settings(continuous: false)), weeks: 12)

        #expect(closed.plan.cycleRecords.isEmpty)
        #expect(closed.plan.lastDay == start.adding(days: 83))
        #expect(TrainerEngine.cycleReview(plan: closed.plan, history: closed.history, today: start.adding(days: 84))?.weeks.count == 12)
    }

    @Test func theComebackContinuesInPerformance() {
        let renewed = running(plan(settings(.comeback, weeks: 8), start: 50_000, peak: 58_000), weeks: 8).plan

        #expect(renewed.cycle?.focus == .performance)
        #expect(renewed.target.name == "Performance")
        #expect(renewed.startMeters == 58_000)
        #expect(renewed.peakMeters == 68_000)
    }

    @Test func thePreviousPeakCanBeKept() {
        let renewed = running(plan(settings()), weeks: 12)
        let today = start.adding(days: 84)
        let kept = TrainerEngine.keepingPeak(renewed.plan, history: renewed.history, today: today, now: now)

        #expect(TrainerEngine.keepablePeak(renewed.plan, today: today) == 85_000)
        #expect(kept.peakMeters == 85_000)
        #expect(kept.ownWeeks.map(\.targetMeters).max() == 85_000)
        #expect(kept.cycleNumber == 2)
        #expect(TrainerEngine.keepablePeak(kept, today: today) == nil)
    }

    @Test func theOutlookShowsDoneCurrentAndForecast() {
        let outlook = TrainerEngine.cycleOutlook(running(plan(settings()), weeks: 12).plan, today: start.adding(days: 84))

        #expect(outlook.map(\.number) == [1, 2, 3, 4])
        #expect(outlook.map(\.peakMeters) == [85_000, 88_000, 88_000, 88_000])
        #expect(outlook[1].state == .current(week: 1))
        #expect(outlook[2].holdsPeak)
        #expect(outlook[3].state == .forecast)
    }

    @Test func editingTheVolumeMidCycleKeepsTheWeekNumber() {
        let running = running(plan(settings()), weeks: 5)
        let today = start.adding(days: 35)
        let edit = TrainerEdit(startMeters: 72_000, peakMeters: 80_000)
        let edited = TrainerEngine.adjust(running.plan, history: running.history, today: today, now: now, trigger: .edited(edit))

        #expect(edited.weekCount == 12)
        #expect(edited.weeks.map(\.index) == Array(1...12))
        #expect(edited.ownWeeks.map(\.targetMeters).max() == 80_000)
    }

    @Test func anOpenPlanEditedIntoACycleStartsAtWeekOne() {
        let open = TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Correr melhor"), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: makeHistory(), today: start, now: now, startMeters: 60_000, peakMeters: 70_000, dayPreference: days
        )
        let today = start.adding(days: 14)
        let edited = TrainerEngine.adjust(
            open, history: makeHistory(), today: today, now: now,
            trigger: .edited(TrainerEdit(target: TrainerTarget(kind: .text, name: "Performance", cycle: settings())))
        )

        #expect(edited.firstDay == today)
        #expect(edited.weekCount == 12)
        #expect(edited.weeks.first?.number == 1)
        #expect(edited.workouts.contains { $0.day == start })
    }

    @Test func theNextPlanWaitsForItsDate() throws {
        var current = plan(settings(.maintenance, weeks: 8, continuous: false), peak: 72_000)
        let date = start.adding(days: 14)
        current.next = TrainerNextPlan(
            start: date, target: TrainerTarget(kind: .text, name: "Performance", cycle: settings()), structure: current.structure,
            dayPreference: days, startMeters: 72_000, peakMeters: 85_000, paceOverrides: current.paceOverrides
        )
        let first = running(current, weeks: 1).plan
        #expect(!TrainerEngine.isNextPlanDue(first, today: start.adding(days: 12)))

        let second = running(current, weeks: 2)
        let saturday = start.adding(days: 12)
        #expect(TrainerEngine.isNextPlanDue(second.plan, today: saturday))
        let started = TrainerEngine.startingNextPlan(second.plan, history: second.history, today: saturday, now: now)
        #expect(started.next == nil)
        #expect(started.firstDay == date)
        #expect(started.weeks.map(\.index) == Array(-1...12))
        #expect(started.workouts.filter { $0.day < date } == second.plan.workouts.filter { $0.day < date })
        #expect(started.workouts.first { $0.day == date }?.kind == .easy)
        #expect(TrainerEngine.pendingTriggers(started, history: second.history, today: date).isEmpty)
        let closed = TrainerEngine.adjust(started, history: second.history, today: date.adding(days: 7), now: now, trigger: .weekEnded(1))
        #expect(closed.ownWeeks.map(\.targetMeters).max() == 85_000)
    }

    @Test func aMidweekReplacementKeepsTheOldDaysBeforeIt() {
        var current = plan(settings(.maintenance, weeks: 8, continuous: false), peak: 72_000)
        let wednesday = start.adding(days: 2)
        current.next = TrainerNextPlan(
            start: wednesday, target: TrainerTarget(kind: .text, name: "Performance", cycle: settings()), structure: current.structure,
            dayPreference: days, startMeters: 72_000, peakMeters: 85_000, paceOverrides: current.paceOverrides
        )
        let started = TrainerEngine.startingNextPlan(current, history: TrainerHistory(runs: []), today: wednesday, now: now)

        #expect(started.workouts.first { $0.day == start.adding(days: 1) }?.kind == .threshold)
        #expect(started.workouts.first { $0.day == start.adding(days: 5) }?.kind == .easy)
        #expect(started.weeks.filter { $0.start == start }.count == 1)
        #expect(started.firstDay == start.adding(days: 7))
    }

    @Test func cycleDataSurvivesEncoding() throws {
        var renewed = running(plan(settings()), weeks: 12).plan
        renewed.next = TrainerNextPlan(
            start: start, target: renewed.target, structure: renewed.structure, dayPreference: days, startMeters: 72_000, peakMeters: 85_000
        )
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(renewed))

        #expect(decoded.cycleRecords == renewed.cycleRecords)
        #expect(decoded.weeks == renewed.weeks)
        #expect(decoded.next == renewed.next)
        #expect(decoded.target == renewed.target)
        #expect(decoded.cycleNumber == 2)
    }

    @Test func plansWithoutACycleDoNotStoreCycleFields() throws {
        let text = String(decoding: try JSONEncoder().encode(makePlan()), as: UTF8.self)

        #expect(!text.contains("\"cycle"))
        #expect(!text.contains("closedNumber"))
        #expect(!text.contains("\"next\""))
    }
}
