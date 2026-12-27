import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerComebackTests {
    private func start(_ week: Int) -> Day { monday.adding(days: 7 * (week - 1)) }

    private func beforeRuns(weekly: Double) -> [TrainerRun] {
        (1...8).flatMap { week -> [TrainerRun] in
            let first = monday.adding(days: -7 * week)
            let long = 18_000.0
            let other = (weekly - long) / 4
            return [0, 1, 2, 3].map { day in
                TrainerRun(activityId: Int64(week * 10 + day), day: first.adding(days: day), meters: other, seconds: other / 1_000 * 330, kind: .easy)
            } + [TrainerRun(activityId: Int64(week * 10 + 5), day: first.adding(days: 5), meters: long, seconds: 5_600, kind: .long, pauses: 0)]
        }
    }

    private func plan(cycle: Bool, start: Double = 72_000, peak: Double = 85_000, weeks: Int = 16, longDay: Int = 6) -> TrainerPlan {
        let structure: [Int: TrainerDayKind] = longDay == 6
            ? TrainerEngine.defaultStructure : [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .optionalEasy, 6: .off, 7: .long]
        let target = cycle
            ? TrainerTarget(kind: .text, name: "Performance", cycle: TrainerCycleSettings(
                focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000
            ))
            : TrainerTarget(
                kind: .race, name: "Meia", date: monday.adding(days: 7 * (weeks - 1) + 6), distanceMeters: 21_097.5, goalSeconds: 5_700
            )
        return TrainerEngine.create(
            target: target, structure: structure, strength: [], history: TrainerHistory(runs: beforeRuns(weekly: 72_000)),
            today: monday, now: now, startMeters: start, peakMeters: peak
        )
    }

    private func long(_ plan: TrainerPlan, _ week: Int) -> Double {
        plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == start(week) }?.totalMeters ?? 0
    }

    private func taper(_ plan: TrainerPlan) -> [Double] {
        plan.weeks.filter { $0.phase == .taper }.map(\.targetMeters)
    }

    private func done(_ plan: TrainerPlan, weeks: Set<Int>) -> [TrainerRun] {
        plan.workouts.filter { weeks.contains(monday.days(until: $0.day) / 7 + 1) && $0.day >= monday && $0.totalMeters > 0 }.map { workout in
            TrainerRun(
                activityId: Int64(5_000 + monday.days(until: workout.day)), day: workout.day, meters: workout.totalMeters,
                seconds: workout.totalMeters / 1_000 * (workout.paceLow ?? 330), kind: runKind(workout.kind), pauses: TrainerEngine.plannedPauses(of: workout)
            )
        }
    }

    private struct Life {
        var plan: TrainerPlan
        var runs: [TrainerRun]
    }

    private func history(_ runs: [TrainerRun], synced: Day?) -> TrainerHistory {
        TrainerHistory(runs: beforeRuns(weekly: 72_000) + runs, predictions: [10_000: 2_580], syncedOn: synced)
    }

    private func close(_ life: Life, today: Day, synced: Day? = nil) -> TrainerPlan {
        let history = history(life.runs, synced: synced ?? today)
        return TrainerEngine.pendingTriggers(life.plan, history: history, today: today).reduce(life.plan) { plan, trigger in
            TrainerEngine.adjust(plan, history: history, today: today, now: now, trigger: trigger)
        }
    }

    private func living(_ plan: TrainerPlan, through last: Int, resting: Set<Int>) -> Life {
        var life = Life(plan: plan, runs: [])
        for week in 1...last {
            if !resting.contains(week) { life.runs += done(life.plan, weeks: [week]) }
            life.plan = close(life, today: start(week + 1))
        }
        return life
    }

    private func kilometers(_ plan: TrainerPlan, _ weeks: ClosedRange<Int>) -> [Int] {
        weeks.compactMap { week in plan.weeks.first { $0.start == start(week) }.map { Int($0.targetMeters / 1_000) } }
    }

    @Test(arguments: [false, true]) func threeEmptyWeeksRestartAtSixtyPercentAndReturnInFiveWeeks(cycle: Bool) throws {
        let life = living(plan(cycle: cycle), through: 6, resting: [4, 5, 6])
        let comeback = try #require(life.plan.comeback)
        #expect(comeback == TrainerComeback(start: start(7), weeks: 5, emptyWeeks: 3, normalMeters: comeback.normalMeters, longMeters: comeback.longMeters))
        let normal = comeback.normalMeters
        let expected = [0.6, 0.7, 0.8, 0.9, 1].map { Int(($0 * normal / 1_000).rounded()) }
        #expect(kilometers(life.plan, 7...11) == expected)
        #expect(life.plan.versions.last?.summary.contains("Foram 3 semanas sem correr") == true)
        #expect(life.plan.weeks.filter { $0.start >= start(7) && $0.start < comeback.end }.allSatisfy { !$0.isRecovery })
        #expect(life.plan.heldLongs.isEmpty && life.plan.cappedLongs.isEmpty)

        let first = life.plan.workouts.filter { $0.day >= start(7) && $0.day < start(8) }
        #expect(!first.contains { $0.kind == .threshold || $0.kind == .vo2max })
        #expect(first.allSatisfy { $0.variant == nil })
        #expect(first.contains { $0.kind == .long })
        let second = life.plan.workouts.filter { $0.day >= start(8) && $0.day < start(9) }
        #expect(second.contains { $0.kind == .threshold || $0.kind == .vo2max })
    }

    @Test func theRampOfSeventyTwoKilometers() {
        let comeback = TrainerComeback(start: monday, weeks: 5, emptyWeeks: 3, normalMeters: 72_000, longMeters: 20_000)
        #expect((0..<5).map { Int(comeback.volume(at: $0) / 1_000) } == [43, 50, 58, 65, 72])
    }

    @Test(arguments: [(2, 3), (3, 5), (6, 5), (7, 8)]) func theRampFollowsTheLengthOfTheBreak(empty: Int, weeks: Int) throws {
        let life = living(plan(cycle: true), through: 3 + empty, resting: Set(4..<(4 + empty)))
        let comeback = try #require(life.plan.comeback)
        #expect(comeback.emptyWeeks == empty)
        #expect(comeback.weeks == weeks)
        #expect(comeback.start == start(4 + empty))
    }

    @Test func oneEmptyWeekKeepsThePlan() {
        #expect(living(plan(cycle: true), through: 4, resting: [4]).plan.comeback == nil)
    }

    @Test(arguments: [false, true]) func theLongGrowsAtMostTenPercentOverThePreviousOnes(cycle: Bool) throws {
        let life = living(plan(cycle: cycle), through: 9, resting: [4, 5, 6, 7, 8, 9])
        let comeback = try #require(life.plan.comeback)
        let weeks = life.plan.weeks.filter { $0.start >= comeback.start && $0.start < comeback.end }
        let longs = weeks.map(\.longMeters)
        #expect(longs[0] <= TrainerEngine.roundKilometers(comeback.longMeters * 0.6))
        for (before, after) in zip(longs, longs.dropFirst()) { #expect(after <= before * 1.1) }
        for week in weeks {
            let long = life.plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == week.start }
            #expect(long?.totalMeters == week.longMeters)
        }
    }

    @Test(arguments: [false, true]) func openingTheAppOnlyOnTheReturnGivesTheSameRamp(cycle: Bool) throws {
        let weekly = living(plan(cycle: cycle), through: 6, resting: [4, 5, 6])
        var away = living(plan(cycle: cycle), through: 3, resting: [])
        let wednesday = start(7).adding(days: 2)
        away.runs.append(TrainerRun(activityId: 9_001, day: start(7).adding(days: 1), meters: 6_000, seconds: 2_100, kind: .easy))
        let back = close(away, today: wednesday)

        #expect(back.comeback == weekly.plan.comeback)
        #expect(kilometers(back, 7...11) == kilometers(weekly.plan, 7...11))
        #expect(TrainerEngine.pendingTriggers(back, history: history(away.runs, synced: wednesday), today: wednesday).isEmpty)
    }

    @Test func theRampCountsFromTheWeekWithTheFirstRun() throws {
        var away = living(plan(cycle: true), through: 3, resting: [])
        away.runs.append(TrainerRun(activityId: 9_001, day: start(7).adding(days: 5), meters: 6_000, seconds: 2_100, kind: .easy))
        let back = close(away, today: start(8))
        let comeback = try #require(back.comeback)
        #expect(comeback.start == start(7))
        #expect(kilometers(back, 8...8) == [Int(comeback.volume(at: 1) / 1_000)])
        #expect(back.versions.contains { $0.summary.contains("2ª") })
    }

    @Test func withoutASyncTheBreakIsNotAssumed() {
        var life = living(plan(cycle: true), through: 3, resting: [])
        life.plan = close(life, today: start(7), synced: start(4))
        #expect(life.plan.comeback == nil)
        life.plan = close(Life(plan: life.plan, runs: []), today: start(8), synced: start(4))
        #expect(life.plan.comeback == nil)
    }

    @Test func aRunSyncedLateCancelsTheReturn() throws {
        var life = living(plan(cycle: true), through: 5, resting: [4, 5])
        #expect(life.plan.comeback != nil)
        life.runs.append(TrainerRun(activityId: 9_001, day: start(5).adding(days: 6), meters: 12_000, seconds: 4_000, kind: .easy))
        let revisited = close(life, today: start(6))
        #expect(revisited.comeback == nil)
        #expect(revisited.versions.last?.summary.contains("não houve parada") == true)
        #expect(kilometers(revisited, 6...7).allSatisfy { $0 >= 57 })
    }

    @Test(arguments: [false, true]) func afterTheRampTheVolumeHasNoJump(cycle: Bool) throws {
        var life = living(plan(cycle: cycle), through: 6, resting: [4, 5, 6])
        let comeback = try #require(life.plan.comeback)
        for week in 7...13 {
            life.runs += done(life.plan, weeks: [week])
            life.plan = close(life, today: start(week + 1))
        }
        #expect(kilometers(life.plan, 7...11) == (0..<5).map { Int(comeback.volume(at: $0) / 1_000) })
        let after = life.plan.weeks.filter { $0.start >= comeback.end && $0.phase != .taper }
        var previous = comeback.normalMeters
        for week in after where !week.isRecovery {
            #expect(week.targetMeters <= previous + 7_000)
            previous = week.targetMeters
        }
        #expect(life.plan.weeks.first { $0.start == comeback.end }?.isRecovery == false)
    }

    @Test func aFlatCycleGrowsBackByWeekAndEndsTheReturn() throws {
        var life = living(plan(cycle: true, start: 72_000, peak: 72_000), through: 6, resting: [5, 6])
        #expect(life.plan.comeback != nil)
        var previous = 0.0
        for week in 7...11 {
            let planned = try #require(life.plan.weeks.first { $0.start == start(week) })
            if week > 9, !planned.isRecovery { #expect(planned.targetMeters <= previous * 1.06) }
            if !planned.isRecovery { previous = planned.targetMeters }
            life.runs += done(life.plan, weeks: [week])
            life.plan = close(life, today: start(week + 1))
        }
        #expect(previous == 72_000)
        #expect(life.plan.weeks.filter { $0.start >= start(12) && !$0.isRecovery }.allSatisfy { $0.targetMeters == 72_000 })
    }

    @Test(arguments: [false, true]) func aLightWeekByHandHoldsTheStepOfTheReturn(cycle: Bool) throws {
        let life = living(cycle ? plan(cycle: true) : plan(cycle: false, start: 60_000, peak: 72_000), through: 6, resting: [4, 5, 6])
        let light = TrainerEngine.adjust(
            life.plan, history: history(life.runs, synced: start(7)), today: start(7), now: now, trigger: .lightWeek(start(8))
        )
        let second = kilometers(life.plan, 8...8)[0]
        let first = Double(kilometers(life.plan, 7...7)[0])
        #expect(kilometers(light, 8...8)[0] == Int((first * TrainerEngineConstants.recoveryVolumeShare).rounded()))
        #expect(kilometers(light, 8...8)[0] < second)
        #expect(kilometers(light, 9...9)[0] == second)
    }

    @Test func endingByHandOnTheReturnKeepsTheLongLimit() throws {
        var life = living(plan(cycle: false, weeks: 18), through: 7, resting: [4, 5, 6, 7])
        let friday = start(8).adding(days: 4)
        life.runs += done(life.plan, weeks: [8]).filter { $0.day < friday }
        let ended = try #require(TrainerEngine.endWeek(life.plan, history: history(life.runs, synced: friday), today: friday, now: now))
        let longest = life.runs.filter { $0.day >= start(8) }.map(\.meters).max() ?? 0
        #expect(long(ended, 9) == long(close(life, today: start(9)), 9))
        #expect(long(ended, 9) <= longest * TrainerEngineConstants.comebackLongGrowth)
        let revisited = close(Life(plan: ended, runs: life.runs), today: start(9))
        #expect(long(revisited, 9) == long(ended, 9))
    }

    @Test func theLongOfTheNextShownWeekStillCountsWhenEndingByHand() throws {
        func ended(_ first: WeekStart) throws -> TrainerPlan {
            try WeekStart.$scoped.withValue(first) {
                var life = living(plan(cycle: false, weeks: 18, longDay: 7), through: 7, resting: [4, 5, 6, 7])
                let friday = start(8).adding(days: 4)
                life.runs += done(life.plan, weeks: [8]).filter { $0.day < friday }
                return try #require(TrainerEngine.endWeek(life.plan, history: history(life.runs, synced: friday), today: friday, now: now))
            }
        }
        let sunday = try ended(.sunday)
        #expect(long(sunday, 9) > long(try ended(.monday), 9))
        #expect(long(sunday, 9) <= long(sunday, 8) * TrainerEngineConstants.comebackLongGrowth)
    }

    @Test func theTaperAfterTheRampIsTheSameAtEveryClosing() throws {
        var life = living(plan(cycle: false, weeks: 12), through: 7, resting: [5, 6, 7])
        let comeback = try #require(life.plan.comeback)
        let expected = TrainerEngineConstants.taperShares.map { TrainerEngine.roundKilometers(min(comeback.normalMeters, 85_000) * $0) }
        #expect(taper(life.plan) == expected)
        for week in 8...10 {
            life.runs += done(life.plan, weeks: [week])
            life.plan = close(life, today: start(week + 1))
            #expect(taper(life.plan) == expected)
            let ramp = life.plan.weeks.filter { $0.start >= comeback.start && $0.phase != .taper }.map(\.targetMeters).max() ?? 0
            #expect(taper(life.plan).allSatisfy { $0 <= ramp })
        }
        let lower = TrainerEngine.adjust(
            life.plan, history: history(life.runs, synced: start(11)), today: start(10), now: now,
            trigger: .edited(TrainerEdit(startMeters: 38_000, peakMeters: 85_000))
        )
        #expect(taper(lower).allSatisfy { $0 < expected[0] })
        #expect(zip(taper(lower), expected).allSatisfy { $0 < $1 })
    }

    @Test func theLongBeforeTheBreakIsTheOneOfTheLastNormalWeek() throws {
        let life = living(plan(cycle: false, weeks: 18), through: 7, resting: [5, 6, 7])
        #expect(life.plan.weeks.first { $0.start == start(4) }?.isRecovery == true)
        let normal = try #require(life.runs.last { $0.kind == .long && $0.day < start(4) })
        let light = try #require(life.runs.last { $0.kind == .long && $0.day < start(5) })
        #expect(light.meters < normal.meters)
        #expect(life.plan.comeback?.longMeters == normal.meters)
    }

    @Test(arguments: [2, 3, 6], [false, true]) func weekByWeekTheLongKeepsTheLimitAndTheTaperNeverGrows(empty: Int, cycle: Bool) throws {
        for byHand in [false, true] {
            let resting = Set(4..<(4 + empty))
            var life = living(plan(cycle: cycle, weeks: 20), through: 3 + empty, resting: resting)
            let comeback = try #require(life.plan.comeback)
            let last = cycle ? 4 + empty + comeback.weeks + TrainerEngineConstants.comebackLimitBlocks * TrainerEngineConstants.recoveryEvery : 18
            var tapers = taper(life.plan)
            for week in (4 + empty)...last {
                if let active = life.plan.comeback {
                    let longest = life.runs.filter { $0.day >= start(week).adding(days: -TrainerEngineConstants.comebackLongWindowDays) }.map(\.meters).max()
                    let limit = longest.map { $0 * TrainerEngineConstants.comebackLongGrowth } ?? active.longMeters * TrainerEngineConstants.comebackLongShare
                    if (longest ?? 0) < active.longMeters { #expect(long(life.plan, week) <= limit.rounded(.up), "semana \(week)") }
                }
                let friday = start(week).adding(days: 4)
                let ends = byHand && week.isMultiple(of: 2)
                life.runs += done(life.plan, weeks: [week]).filter { !ends || $0.day < friday }
                if ends, let ended = TrainerEngine.endWeek(life.plan, history: history(life.runs, synced: friday), today: friday, now: now) {
                    life.plan = ended
                }
                life.plan = close(life, today: start(week + 1))
                let next = taper(life.plan)
                #expect(zip(next, tapers).allSatisfy { $0 <= $1 }, "semana \(week)")
                tapers = next
            }
            if cycle { #expect(life.plan.comeback == nil) }
        }
    }

    @Test func theRampNeverPassesTheTaper() {
        let original = plan(cycle: false, weeks: 10)
        let life = living(original, through: 7, resting: [5, 6, 7])
        let taper = life.plan.weeks.filter { $0.phase == .taper }
        #expect(taper.count == original.weeks.filter { $0.phase == .taper }.count)
        for week in taper {
            let planned = original.weeks.first { $0.start == week.start }?.targetMeters ?? 0
            #expect(week.targetMeters <= planned)
        }
        #expect(life.plan.workouts.contains { $0.kind == .race })
    }

    @Test(arguments: [false, true]) func editsRequestsAndSignalsKeepTheRamp(cycle: Bool) throws {
        let life = living(plan(cycle: cycle), through: 6, resting: [4, 5, 6])
        let today = start(7)
        let history = history(life.runs, synced: today)
        let ramp = kilometers(life.plan, 7...11)
        let slower = TrainerEngine.adjust(
            life.plan, history: history, today: today, now: now, trigger: .edited(TrainerEdit(paceOverrides: [.easy: life.plan.paces.easy + 8]))
        )
        #expect(kilometers(slower, 7...11) == ramp)
        #expect(!slower.workouts.contains { $0.day >= start(7) && $0.day < start(8) && ($0.kind == .threshold || $0.kind == .vo2max) })
        let preference = TrainerDayPreference(runs: 5, optional: false, offDays: [2, 6], longDay: 7)
        let moved = TrainerEngine.changeDays(
            slower, preference: preference, structure: TrainerEngine.suggestedStructure(preference), history: history, today: today, now: now
        )
        #expect(kilometers(moved, 7...11) == ramp)
        let toggled = TrainerEngine.adjust(moved, history: history, today: today, now: now, trigger: .strengthChanged)
        #expect(kilometers(toggled, 7...11) == ramp)

        var restarted = life
        restarted.plan = TrainerEngine.adjust(
            life.plan, history: history, today: today, now: now, trigger: .edited(TrainerEdit(startMeters: 50_000, peakMeters: 70_000))
        )
        #expect(restarted.plan.comeback == nil)
        #expect(kilometers(restarted.plan, 7...7) == [50] || cycle)
    }

    @Test func reclosingRestoresTheStateBeforeTheReturn() throws {
        let life = living(plan(cycle: true), through: 5, resting: [4, 5])
        let today = start(6)
        let again = try #require(TrainerEngine.reclose(life.plan, history: history(life.runs, synced: today), today: today, now: now))
        #expect(again.comeback == life.plan.comeback)
        #expect(kilometers(again, 6...8) == kilometers(life.plan, 6...8))
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(again))
        #expect(decoded.comeback == again.comeback)
    }

    @Test func aPlanMadeOnTheReturnKeepsTheChosenVolume() {
        let fresh = TrainerEngine.create(
            target: halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: beforeRuns(weekly: 72_000)),
            today: monday.adding(days: 28), now: now, startMeters: 40_000, peakMeters: 50_000
        )
        let life = Life(plan: fresh, runs: done(fresh, weeks: [5]))
        #expect(close(life, today: start(6)).comeback == nil)
    }

    @Test(arguments: [false, true]) func aLongBreakSeenOnlyOnTheReturnGivesTheEightWeekRamp(cycle: Bool) throws {
        let weekly = living(plan(cycle: cycle), through: 10, resting: Set(4...10))
        let away = living(plan(cycle: cycle), through: 3, resting: [])
        let back = close(away, today: start(11))
        #expect(back.comeback?.weeks == 8)
        #expect(back.comeback == weekly.plan.comeback)
        #expect(kilometers(back, 11...13) == kilometers(weekly.plan, 11...13))
        #expect(back.weeks.first { $0.start == start(11) }?.easyOnly == true)
    }
}
