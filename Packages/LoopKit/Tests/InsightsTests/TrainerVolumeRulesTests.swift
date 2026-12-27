import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct TrainerVolumeRulesTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let six = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)

    private func race(_ meters: Double, weeks: Int, weekday: Int = 7) -> TrainerTarget {
        TrainerTarget(
            kind: .race, name: "Prova", date: monday.adding(days: (weeks - 1) * 7 + weekday - 1), distanceMeters: meters,
            goalSeconds: meters / 1_000 * 260
        )
    }

    private func cycle(_ focus: TrainerFocus = .performance, reference: Double? = 10_000, weeks: Int = 12, continuous: Bool = true) -> TrainerTarget {
        TrainerTarget(kind: .text, name: "Ciclo", cycle: TrainerCycleSettings(
            focus: focus, referenceMeters: reference, weeks: weeks, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        ))
    }

    private func plan(
        _ target: TrainerTarget, start: Double, peak: Double, days: TrainerDayPreference? = nil, easy: Double = 303, threshold: Double = 250,
        today: Day? = nil, light: [Day] = [], history: TrainerHistory = TrainerHistory(runs: [])
    ) -> TrainerPlan {
        let days = days ?? six
        return TrainerEngine.create(
            target: target, structure: TrainerEngine.suggestedStructure(days), strength: [], history: history, today: today ?? monday, now: now,
            startMeters: start, peakMeters: peak, lightWeeks: light, dayPreference: days,
            paceOverrides: [.easy: easy, .long: easy, .threshold: threshold]
        )
    }

    private func kilometers(_ plan: TrainerPlan, _ value: (TrainerWeek) -> Double = { $0.targetMeters }) -> [Int] {
        plan.ownWeeks.map { Int(value($0) / 1_000) }
    }

    private func items(_ plan: TrainerPlan, _ week: TrainerWeek) -> [TrainerWorkout] {
        plan.workouts.filter { $0.day.isoWeekStart == week.start && $0.totalMeters > 0 }
    }

    private func closing(_ plan: TrainerPlan, weeks: Int) -> TrainerPlan {
        var current = plan
        var history = TrainerHistory(runs: [])
        var id: Int64 = 1
        for index in 1...weeks {
            guard let week = current.weeks.first(where: { $0.index == index }) else { break }
            history.predictionSeries[week.start] = [10_000: 2_460 - Double(index)]
            for workout in current.workouts where workout.day.isoWeekStart == week.start && workout.totalMeters > 0 {
                history.runs.append(TrainerRun(
                    activityId: id, day: workout.day, meters: workout.totalMeters, seconds: workout.totalMeters / 1_000 * (workout.paceLow ?? 300), kind: .easy
                ))
                id += 1
            }
            current = TrainerEngine.adjust(current, history: history, today: week.start.adding(days: 7), now: now, trigger: .weekEnded(index))
        }
        return current
    }

    @Test func theMarathonLongGoesPastTwentyFourKilometers() {
        let marathon = plan(race(42_195, weeks: 18), start: 80_000, peak: 100_000, easy: 285, threshold: 240)
        let half = plan(race(21_097.5, weeks: 14), start: 80_000, peak: 100_000, easy: 285, threshold: 240)

        #expect((marathon.weeks.map(\.longMeters).max() ?? 0) > 24_000)
        #expect(marathon.weeks.allSatisfy { $0.longMeters <= 32_000 && $0.longMeters / 1_000 * marathon.paces.long <= 150 * 60 })
        #expect((half.weeks.map(\.longMeters).max() ?? 0) <= 24_000)
    }

    @Test func theLightWeekLongIsThreeQuartersOfTheLastNormalOne() throws {
        let plan = plan(race(42_195, weeks: 18), start: 80_000, peak: 100_000, easy: 285, threshold: 240)

        for (index, week) in plan.weeks.enumerated() where week.isRecovery {
            let block = plan.weeks[..<index].suffix(3)
            let last = try #require(block.last)
            #expect(week.longMeters <= (last.longMeters * 0.75 / 1_000).rounded() * 1_000)
            #expect(block.allSatisfy { week.longMeters < $0.longMeters })
        }
    }

    @Test func theTaperFollowsTheVolumeThePlanReached() {
        let plan = plan(race(21_097.5, weeks: 6), start: 40_000, peak: 70_000)
        let reached = plan.weeks.filter { !$0.isRecovery && $0.phase != .taper }.map(\.targetMeters).max() ?? 0

        #expect(reached < 70_000)
        #expect(plan.weeks.suffix(2).map(\.targetMeters) == [0.7, 0.5].map { (reached * $0 / 1_000).rounded() * 1_000 })
    }

    @Test func aLightWeekMarkedByHandDoesNotRaiseTheStep() {
        let expected = [60, 48, 60, 60, 60, 48, 68, 68, 68, 54, 76, 76]
        let created = plan(cycle(), start: 60_000, peak: 76_000, light: [monday.adding(days: 7)])
        let edited = TrainerEngine.applyEdit(
            closing(created, weeks: 5), edit: TrainerEdit(paceOverrides: [.easy: 306, .long: 306, .threshold: 250]), history: TrainerHistory(runs: []),
            today: monday.adding(days: 36), now: now
        )

        #expect(kilometers(created) == expected)
        for weeks in [2, 3, 5, 7] { #expect(kilometers(closing(created, weeks: weeks), \.skeletonMeters) == expected) }
        #expect(kilometers(edited, \.skeletonMeters) == expected)
    }

    @Test func aLowVolumeLightWeekReallyDrops() {
        for target in [race(10_000, weeks: 12), cycle(.comeback, weeks: 8)] {
            let plan = plan(target, start: 36_000, peak: 42_000, days: TrainerDayPreference(runs: 5, optional: false, offDays: [], longDay: 6), easy: 390, threshold: 340)
            for (index, week) in plan.weeks.enumerated() where week.isRecovery && index > 0 {
                #expect(week.plannedMeters <= plan.weeks[index - 1].plannedMeters * 0.9)
            }
            #expect(plan.weeks.filter { $0.phase != .taper }.allSatisfy { $0.plannedMeters <= $0.targetMeters + 3_000 })
            #expect(plan.workouts.filter { $0.kind == .easy }.allSatisfy { $0.totalMeters >= 5_000 })
        }
    }

    @Test(arguments: [(5_000.0, 20_000.0), (10_000, 50_000), (21_097.5, 50_000), (42_195, 60_000), (42_195, 24_000)])
    func theRaceWeekEasyRunsFitInHalfOfTheVolume(meters: Double, start: Double) throws {
        let plan = plan(race(meters, weeks: 12), start: start, peak: start * 1.2)
        let week = try #require(plan.weeks.last)
        let runs = items(plan, week)
        let easy = runs.filter { $0.kind != .race }

        #expect(!easy.isEmpty)
        #expect(easy.count == 1 || easy.reduce(0) { $0 + $1.totalMeters } <= week.targetMeters)
        #expect(easy.count == min(6, max(1, Int(week.targetMeters / 5_000))))
        #expect(abs(week.plannedMeters - runs.reduce(0) { $0 + $1.totalMeters }) < 1)
        #expect(easy.map(\.day).max() == plan.workouts.filter { plan.structure[$0.day.isoWeekday] != .off && $0.day.isoWeekStart == week.start && $0.kind != .race }.map(\.day).max())
    }

    @Test func aShortRaceEarlyInTheWeekStartsTheTaperTheWeekBefore() {
        let early = plan(race(10_000, weeks: 10, weekday: 2), start: 50_000, peak: 60_000)
        let late = plan(race(10_000, weeks: 10), start: 50_000, peak: 60_000)

        #expect(early.weeks.suffix(2).allSatisfy { $0.phase == .taper })
        #expect(late.weeks.suffix(2).map(\.phase) == [.specific, .taper])
        #expect(early.weeks[8].longMeters < (early.weeks[6].longMeters))
    }

    @Test func aRacePlanStartingMidweekSizesTheDaysLeft() throws {
        let thursday = monday.adding(days: 3)
        let plan = plan(race(21_097.5, weeks: 14), start: 50_000, peak: 62_000, today: thursday)
        let whole = self.plan(race(21_097.5, weeks: 14), start: 50_000, peak: 62_000)
        let first = try #require(plan.weeks.first)

        #expect(first.targetMeters == 29_000)
        #expect(first.skeletonMeters == 50_000)
        #expect(first.plannedMeters <= 32_000)
        #expect(plan.weeks[1].targetMeters == whole.weeks[0].targetMeters)
        #expect(plan.weeks.count == whole.weeks.count)
        #expect(kilometers(closing(plan, weeks: 3), \.skeletonMeters).prefix(8) == kilometers(plan, \.skeletonMeters).prefix(8))
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(plan))
        #expect(decoded.weeks == plan.weeks)
    }

    @Test func theSwitchWeekCountsWhatTheOldPlanAlreadyHas() throws {
        let thursday = monday.adding(days: 3)
        let old = plan(cycle(), start: 60_000, peak: 70_000)
        let runs = old.workouts.filter { $0.day < thursday && $0.totalMeters > 0 }.enumerated().map { index, workout in
            TrainerRun(activityId: Int64(index + 1), day: workout.day, meters: 15_000, seconds: 4_500, kind: .easy)
        }
        for target in [race(21_097.5, weeks: 14), cycle(.volume, reference: nil)] {
            var waiting = old
            waiting.next = TrainerNextPlan(
                start: thursday, target: target, structure: old.structure, dayPreference: six, startMeters: 60_000, peakMeters: 70_000
            )
            let switched = TrainerEngine.startingNextPlan(waiting, history: TrainerHistory(runs: runs), today: thursday, now: now)
            let week = try #require(switched.weeks.first { $0.start == monday })
            let fresh = switched.workouts.filter { $0.day >= thursday && $0.day < monday.adding(days: 7) }.reduce(0) { $0 + $1.totalMeters }

            #expect(week.earlierMeters == 45_000)
            #expect(fresh <= 60_000 - 45_000 + 8_000)
        }
    }

    @Test func theRenewedPeakStopsAtWhatTheWeekHolds() throws {
        let renewed = closing(plan(cycle(), start: 72_000, peak: 84_000), weeks: 12)
        let peak = try #require(renewed.peakMeters)
        let record = try #require(renewed.cycleRecords.first)

        #expect(renewed.cycleNumber == 2)
        #expect(peak >= 84_000)
        #expect(peak == 84_000 || TrainerEngine.possiblePeak(structure: renewed.structure, peakMeters: peak, paces: renewed.paces, target: renewed.target) == peak)
        #expect(record.reason.contains("Para chegar lá") || record.reason.contains("corridas"))
    }

    @Test func aPeakChosenAboveTheWeekIsKept() {
        let renewed = closing(plan(cycle(), start: 82_000, peak: 92_000), weeks: 12)

        #expect(renewed.cycleRecords.first?.verdict == .increase)
        #expect(renewed.peakMeters == 92_000)
    }

    @Test func aShortReferenceKeepsTheLongestLongNearAQuarterOfABigWeek() {
        for reference in [5_000.0, 10_000] {
            for week in plan(cycle(reference: reference), start: 72_000, peak: 85_000).weeks where !week.isRecovery {
                #expect(week.longMeters <= max(week.targetMeters * 0.25, 19_200))
            }
        }
        #expect(kilometers(plan(cycle(), start: 50_000, peak: 60_000), \.longMeters).max() == 18)
        for reference in [21_097.5, 42_195] {
            let plan = plan(cycle(reference: reference), start: 72_000, peak: 85_000)
            #expect(plan.weeks.contains { $0.longMeters > $0.targetMeters * 0.28 })
        }
    }

    @Test func aShortReferenceNeverShortensTheLongestLongAsTheWeekGrows() {
        for reference in [5_000.0, 10_000] {
            let longest = stride(from: 40_000.0, through: 110_000, by: 1_000).map { meters in
                plan(cycle(reference: reference), start: meters, peak: meters, easy: 270).weeks.map(\.longMeters).max() ?? 0
            }

            #expect(zip(longest, longest.dropFirst()).allSatisfy { $0 <= $1 })
            #expect(longest[24] == 19_000)
            #expect(longest[26] == 19_000)
            #expect(longest[60] == 25_000)
        }
    }

    @Test func aLightWeekThatDoesNotFillLetsTheEasyRunReachTheLong() throws {
        let days = TrainerDayPreference(runs: 5, optional: false, offDays: [], longDay: 6)
        let plan = plan(race(10_000, weeks: 14), start: 80_000, peak: 96_000, days: days, easy: 310, threshold: 260)
        let light = plan.weeks.filter { $0.isRecovery && $0.phase != .taper }
        let easy = light.map { week in items(plan, week).filter { $0.kind == .easy }.map(\.totalMeters).max() ?? 0 }

        #expect(zip(light, easy).allSatisfy { $1 <= $0.longMeters })
        #expect(zip(light, easy).contains { $1 > $0.longMeters - 2_000 })
        for week in plan.weeks where isProgression(week) {
            #expect(items(plan, week).filter { $0.kind == .easy }.allSatisfy { $0.totalMeters + 2_000 <= week.longMeters })
        }
    }

    private func isProgression(_ week: TrainerWeek) -> Bool { !week.isRecovery && week.phase != .taper }

    @Test func theEasyRunFollowsAShorterLong() throws {
        let created = plan(cycle(), start: 72_000, peak: 85_000)
        let first = try #require(created.weeks.first)
        let long = try #require(created.workouts.first { $0.kind == .long })
        let runs = created.workouts.filter { $0.day.isoWeekStart == first.start && $0.totalMeters > 0 }.enumerated().map { index, workout in
            TrainerRun(
                activityId: Int64(index + 1), day: workout.day, meters: workout.day == long.day ? 12_000 : workout.totalMeters,
                seconds: (workout.day == long.day ? 12 : workout.totalMeters / 1_000) * (workout.paceLow ?? 300), kind: workout.kind == .long ? .long : .easy
            )
        }
        var history = TrainerHistory(runs: runs)
        history.predictionSeries = [:]
        let closed = TrainerEngine.adjust(created, history: history, today: monday.adding(days: 7), now: now, trigger: .weekEnded(1))

        for week in closed.weeks where !week.isRecovery {
            let longest = items(closed, week).filter { $0.kind == .easy || $0.kind == .optionalEasy }.map(\.totalMeters).max() ?? 0
            #expect(week.longMeters >= longest + 2_000)
        }
    }

    @Test func theEasyRunStaysTwoKilometersBelowAHeldLong() throws {
        let created = plan(cycle(), start: 72_000, peak: 85_000)
        var week = try #require(created.weeks.first { $0.index == 9 })
        week.longMeters = 14_000
        let share = TrainerEngine.easyShare(
            week: week, weeks: created.weeks, target: created.target, structure: created.structure, history: TrainerHistory(runs: []), today: monday,
            paces: created.paces
        )

        #expect(share.meters == 12_000)
    }

    @Test func theSuggestedStructureSeparatesTheStrongRuns() {
        for runs in 3...7 {
            for long in 1...7 {
                for off in [Set<Int>(), [1], [7], [1, 5], [2, 4], [3, 7], [1, 3, 5]] where !off.contains(long) {
                    let structure = TrainerEngine.suggestedStructure(TrainerDayPreference(runs: runs, optional: false, offDays: off, longDay: long))
                    let quality = (1...7).filter { [.threshold, .vo2max].contains(structure[$0] ?? .off) }
                    #expect(!quality.contains { quality.contains($0 % 7 + 1) })
                }
            }
        }
    }

    @Test func fullWeeksOffRestartTheSuggestionLower() {
        func history(_ idle: Int) -> TrainerHistory {
            TrainerHistory(runs: (1...6).filter { $0 > idle }.flatMap { week in
                [0, 2, 5].map { TrainerRun(activityId: Int64(week * 10 + $0), day: monday.adding(days: -7 * week + $0), meters: 20_000, seconds: 6_000, kind: .easy) }
            })
        }
        func suggestion(_ idle: Int) -> TrainerVolumeSuggestion {
            TrainerEngine.volumeSuggestion(
                history: history(idle), today: monday, plan: nil, review: nil, structure: TrainerEngine.suggestedStructure(six),
                paces: TrainerPaces(easy: 303, long: 303, threshold: 250, vo2max: 230), target: TrainerTarget(kind: .text, name: "")
            )
        }

        #expect(suggestion(1).startMeters == 60_000)
        #expect(suggestion(2).startMeters == 36_000)
        #expect(suggestion(3).startMeters == 36_000)
        #expect(suggestion(2).base.meters == 60_000)
        #expect(TrainerEngine.cycleSuggestedVolumes(
            focus: .comeback, weeks: 8, normalMeters: 60_000, comfortableMeters: 90_000, runs: 5, restartMeters: 36_000
        ).start == 36_000)
    }

    @Test func aFutureStartCountsTheWeeksFromIt() {
        func suggestion(_ start: Day?) -> TrainerVolumeSuggestion {
            let runs = (1...6).flatMap { week in
                [0, 2, 5].map { TrainerRun(activityId: Int64(week * 10 + $0), day: monday.adding(days: -7 * week + $0), meters: 17_000, seconds: 5_100, kind: .easy) }
            }
            return TrainerEngine.volumeSuggestion(
                history: TrainerHistory(runs: runs), today: monday, plan: nil, review: nil, structure: TrainerEngine.suggestedStructure(six),
                paces: TrainerPaces(easy: 303, long: 303, threshold: 250, vo2max: 230), target: race(21_097.5, weeks: 10), start: start
            )
        }

        #expect(suggestion(monday.adding(days: 28)).limit == .deadline(weeks: 4))
        #expect(suggestion(monday.adding(days: 28)).peakMeters < suggestion(nil).peakMeters)
    }

    @Test(arguments: 3...7)
    func everyPlanRespectsTheVolumeInvariants(runs: Int) {
        let days = TrainerDayPreference(runs: runs, optional: false, offDays: [], longDay: 6)
        let targets = [5_000.0, 10_000, 21_097.5, 42_195].map { race($0, weeks: 14) }
            + [5_000.0, 10_000, 21_097.5, 42_195].map { cycle(reference: $0) }
            + TrainerFocus.allCases.filter { $0 != .performance }.map { cycle($0, reference: nil) }
        for target in targets {
            for (easy, volume) in [(270.0, 50_000.0), (303, 72_000), (360, 40_000), (420, 25_000)] {
                let plan = plan(target, start: volume, peak: volume * 1.18, days: days, easy: easy, threshold: easy - 50)
                let detail: Comment = "\(target.name) \(target.distanceMeters ?? 0) \(String(describing: target.cycle?.focus)) \(runs)x \(volume) \(easy)"
                #expect(plan.weeks.allSatisfy { $0.longMeters / 1_000 * plan.paces.long <= 150 * 60 + 1 }, detail)
                for (index, week) in plan.weeks.enumerated() where target.date?.isoWeekStart != week.start {
                    let runs = items(plan, week).filter { $0.kind == .easy || $0.kind == .optionalEasy }
                    #expect(runs.allSatisfy { $0.totalMeters >= 5_000 && $0.totalMeters + (week.isRecovery ? 0 : 2_000) <= week.longMeters }, detail)
                    guard week.isRecovery, index > 0 else { continue }
                    #expect(week.targetMeters < plan.weeks[index - 1].targetMeters, detail)
                    #expect(week.longMeters <= plan.weeks[index - 1].longMeters, detail)
                }
            }
        }
    }
}
