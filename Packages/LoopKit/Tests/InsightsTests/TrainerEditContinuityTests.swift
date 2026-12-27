import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerEditContinuityTests {
    private func racePlan(start: Double = 42_000, peak: Double = 60_000) -> TrainerPlan {
        TrainerEngine.create(
            target: halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: makeHistory(),
            today: monday, now: now, startMeters: start, peakMeters: peak
        )
    }

    private func doneRuns(_ plan: TrainerPlan, before day: Day, skipping: Set<Day> = []) -> [TrainerRun] {
        plan.workouts.filter { $0.day < day && $0.totalMeters > 0 && !skipping.contains($0.day) }.enumerated().map { offset, workout in
            TrainerRun(
                activityId: Int64(5_000 + monday.days(until: workout.day)), day: workout.day, meters: workout.totalMeters,
                seconds: workout.totalMeters / 1_000 * (workout.paceLow ?? 330), kind: runKind(workout.kind), pauses: TrainerEngine.plannedPauses(of: workout)
            )
        }
    }

    private func closed(_ plan: TrainerPlan, weeks: Int) -> (plan: TrainerPlan, history: TrainerHistory) {
        var current = plan
        var history = makeHistory()
        for index in 1...weeks {
            let next = monday.adding(days: 7 * index)
            history = makeHistory()
            history.runs += doneRuns(current, before: next)
            for trigger in TrainerEngine.pendingTriggers(current, history: history, today: next) {
                current = TrainerEngine.adjust(current, history: history, today: next, now: now, trigger: trigger)
            }
        }
        return (current, history)
    }

    private func edit(_ plan: TrainerPlan, _ edit: TrainerEdit, history: TrainerHistory, today: Day) -> TrainerPlan {
        TrainerEngine.adjust(plan, history: history, today: today, now: now, trigger: .edited(edit))
    }

    @Test func changingTheEasyPaceKeepsTheSkeletonOfARacePlan() {
        let (plan, history) = closed(racePlan(), weeks: 5)
        let today = monday.adding(days: 35)
        let edited = edit(plan, TrainerEdit(paceOverrides: [.easy: plan.paces.easy + 5]), history: history, today: today)

        #expect(edited.versions.count == plan.versions.count + 1)
        #expect(edited.weeks.map(\.targetMeters) == plan.weeks.map(\.targetMeters))
        #expect(edited.weeks.map(\.longMeters) == plan.weeks.map(\.longMeters))
        #expect(edited.weeks.map(\.isRecovery) == plan.weeks.map(\.isRecovery))
        #expect(edited.weeks.map(\.thresholdFocus) == plan.weeks.map(\.thresholdFocus))
        #expect(edited.workouts.filter { $0.kind == .threshold || $0.kind == .vo2max }.map(\.title)
            == plan.workouts.filter { $0.kind == .threshold || $0.kind == .vo2max }.map(\.title))
    }

    @Test func theChosenStartIsUsedWhenTheEditChangesIt() {
        let (plan, history) = closed(racePlan(), weeks: 5)
        let today = monday.adding(days: 35)
        let edited = edit(plan, TrainerEdit(startMeters: 40_000, peakMeters: 60_000), history: history, today: today)

        #expect(plan.weeks[5].targetMeters > 40_000)
        #expect(edited.weeks[5].targetMeters == 40_000)
        #expect(edited.weeks[6].targetMeters > 40_000)
    }

    @Test func aLowerPeakLimitsTheVolumeWithoutRestarting() {
        let (plan, history) = closed(racePlan(), weeks: 5)
        let today = monday.adding(days: 35)
        let edited = edit(plan, TrainerEdit(startMeters: 42_000, peakMeters: 46_000), history: history, today: today)

        #expect(edited.weeks[5...].allSatisfy { $0.targetMeters <= 46_000 })
        #expect(edited.weeks[5].targetMeters == 46_000)
    }

    @Test func anEditKeepsTheLongHeldByTheFailedOnes() throws {
        let original = racePlan(start: 60_000, peak: 80_000)
        var history = makeHistory()
        let longs = original.workouts.filter { $0.kind == .long }.prefix(2)
        history.runs += longs.enumerated().map { offset, long in
            TrainerRun(activityId: Int64(900 + offset), day: long.day, meters: long.totalMeters * 0.5, seconds: 3_000, kind: .long)
        }
        let first = TrainerEngine.adjust(original, history: history, today: monday.adding(days: 7), now: now, trigger: .weekEnded(1))
        let today = monday.adding(days: 14)
        let held = TrainerEngine.adjust(first, history: history, today: today, now: now, trigger: .weekEnded(2))
        try #require(!held.heldLongs.isEmpty)

        let edited = edit(held, TrainerEdit(paceOverrides: [.easy: held.paces.easy + 5]), history: history, today: today)

        #expect(edited.heldLongs == held.heldLongs)
        #expect(edited.weeks.prefix(5).map(\.longMeters) == held.weeks.prefix(5).map(\.longMeters))
        #expect(edited.weeks.prefix(5).map(\.targetMeters) == held.weeks.prefix(5).map(\.targetMeters))
    }

    @Test func anEditKeepsTheActivePainRequest() throws {
        let (plan, history) = closed(racePlan(), weeks: 2)
        let today = monday.adding(days: 14)
        let hurt = TrainerEngine.adjust(
            plan, history: history, today: today, now: now, trigger: .request(TrainerRequest(category: .pain, text: "dor", from: today))
        )
        let edited = edit(hurt, TrainerEdit(outAndBack: !hurt.outAndBack), history: history, today: today)
        let week = { (plan: TrainerPlan) in plan.workouts.filter { $0.day >= today && $0.day < today.adding(days: 7) }.reduce(0) { $0 + $1.totalMeters } }

        #expect(week(hurt) < week(plan))
        #expect(abs(week(edited) - week(hurt)) <= 4_000)
    }
}

@Suite struct TrainerEditCurrentWeekTests {
    private let wednesday = monday.adding(days: 16)
    private var week: Day { wednesday.isoWeekStart }
    private var nextWeek: Day { week.adding(days: 7) }

    private var racePlan: TrainerPlan {
        TrainerEngine.create(
            target: halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: makeHistory(),
            today: monday, now: now, startMeters: 50_000, peakMeters: 65_000
        )
    }

    private var cyclePlan: TrainerPlan {
        let settings = TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 90_000
        )
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Performance", cycle: settings), structure: TrainerEngine.defaultStructure, strength: [],
            history: makeHistory(), today: monday, now: now, startMeters: 50_000, peakMeters: 65_000
        )
    }

    private func history(of plan: TrainerPlan, until day: Day) -> TrainerHistory {
        var result = makeHistory()
        result.runs += plan.workouts.filter { $0.day <= day && $0.totalMeters > 0 }.map { workout in
            TrainerRun(
                activityId: Int64(5_000 + monday.days(until: workout.day)), day: workout.day, meters: workout.totalMeters,
                seconds: workout.totalMeters / 1_000 * 330, kind: runKind(workout.kind)
            )
        }
        return result
    }

    private var movedStructure: (preference: TrainerDayPreference, structure: [Int: TrainerDayKind]) {
        let preference = TrainerDayPreference(runs: 5, optional: false, offDays: [2, 6], longDay: 7)
        return (preference, TrainerEngine.suggestedStructure(preference))
    }

    private func week(_ plan: TrainerPlan) -> [TrainerWorkout] { plan.workouts.filter { $0.day.isoWeekStart == week } }

    @Test(arguments: [false, true]) func newDaysStartNextWeek(cycle: Bool) throws {
        let plan = cycle ? cyclePlan : racePlan
        let done = history(of: plan, until: wednesday)
        let (preference, structure) = movedStructure
        let edited = TrainerEngine.adjust(
            plan, history: done, today: wednesday, now: now, trigger: .edited(TrainerEdit(structure: structure, dayPreference: preference))
        )

        #expect(edited.structure == structure)
        #expect(week(edited) == week(plan))
        #expect(edited.weeks.first { $0.start == week } == plan.weeks.first { $0.start == week })
        #expect(edited.workouts.first { $0.day >= nextWeek && $0.kind == .long }?.day == nextWeek.adding(days: 6))
        #expect(edited.versions.last?.summary.contains("a partir de \(TrainerEngineText.dayLabel(nextWeek))") == true)
        #expect(edited.versions.last?.changes.allSatisfy { change in change.day.map { $0 >= nextWeek } ?? true } == true)
    }

    @Test func paceEditedWithTheDaysChangesTheCurrentWeekOnTheOldDays() throws {
        let plan = racePlan
        let done = history(of: plan, until: wednesday)
        let (preference, structure) = movedStructure
        let edited = TrainerEngine.adjust(
            plan, history: done, today: wednesday, now: now,
            trigger: .edited(TrainerEdit(structure: structure, paceOverrides: [.long: plan.paces.long + 10], dayPreference: preference))
        )

        #expect(week(edited).map(\.kind) == week(plan).map(\.kind))
        let before = try #require(week(plan).first { $0.day > wednesday && $0.kind == .long })
        let after = try #require(week(edited).first { $0.day == before.day })
        #expect(try #require(after.paceHigh) > #require(before.paceHigh))
    }

    @Test(arguments: [false, true]) func aNewGoalKeepsTheStartedWeek(toCycle: Bool) throws {
        let plan = racePlan
        let done = history(of: plan, until: wednesday)
        var target = plan.target
        if toCycle {
            target = cyclePlan.target
        } else {
            target.date = raceDay.adding(days: 21)
            target.distanceMeters = 10_000
        }
        let edited = TrainerEngine.adjust(plan, history: done, today: wednesday, now: now, trigger: .edited(TrainerEdit(target: target)))

        #expect(edited.target == target)
        #expect(week(edited) == week(plan))
        #expect(edited.weeks.map(\.start) == edited.weeks.map(\.start).sorted())
        #expect(Set(edited.workouts.map(\.day)).count == edited.workouts.count)
        #expect(edited.versions.last?.summary.contains("a partir de") == true)
    }

    @Test func aNewGoalAppliesAtOnceInAWeekWithoutRuns() {
        let plan = racePlan
        let done = history(of: plan, until: week.adding(days: -1))
        var target = plan.target
        target.distanceMeters = 10_000
        target.date = week.adding(days: 6)
        let edited = TrainerEngine.adjust(plan, history: done, today: week, now: now, trigger: .edited(TrainerEdit(target: target)))

        #expect(week(edited).contains { $0.kind == .race })
        #expect(edited.versions.last?.summary.contains("a partir de") == false)
    }

    @Test func aNewRaceInsideTheStartedWeekAppliesAtOnce() {
        let plan = racePlan
        var target = plan.target
        target.date = week.adding(days: 6)
        let edited = TrainerEngine.adjust(
            plan, history: history(of: plan, until: wednesday), today: wednesday, now: now, trigger: .edited(TrainerEdit(target: target))
        )
        #expect(week(edited).last?.kind == .race)
    }

    @Test func aPlanThatHasNotStartedChangesFromItsFirstDay() {
        let plan = racePlan
        let (preference, structure) = movedStructure
        let edited = TrainerEngine.adjust(
            plan, history: makeHistory(), today: monday.adding(days: -5), now: now,
            trigger: .edited(TrainerEdit(structure: structure, dayPreference: preference))
        )
        #expect(edited.workouts.first { $0.kind == .long }?.day == monday.adding(days: 6))
    }

    @Test func daysEditedAfterAReorganizedWeekKeepItAndTheOriginal() throws {
        let plan = racePlan
        let done = history(of: plan, until: wednesday)
        let friday = wednesday.adding(days: 2)
        let swapped = TrainerEngine.swapWorkouts(plan, friday, friday.adding(days: -1), now: now)
        let (preference, structure) = movedStructure
        let edited = TrainerEngine.adjust(
            swapped, history: done, today: wednesday, now: now, trigger: .edited(TrainerEdit(structure: structure, dayPreference: preference))
        )
        #expect(week(edited) == week(swapped))
        #expect(edited.weekOriginals[week] == week(plan))

        var full = done
        full.runs += history(of: edited, until: nextWeek.adding(days: -1)).runs.filter { $0.day > wednesday }
        let closed = TrainerEngine.adjust(edited, history: full, today: nextWeek, now: now, trigger: .weekEnded(3))
        #expect(week(closed) == week(swapped))
        #expect(closed.workouts.first { $0.day >= nextWeek && $0.kind == .long }?.day == nextWeek.adding(days: 6))
    }

    @Test(arguments: [false, true]) func daysEditedReorganizedAndClosedWithSignalsGiveALighterWeekOnTheNewDays(cycle: Bool) throws {
        let base = cycle ? cyclePlan : racePlan
        let light = week.adding(days: -7)
        let plan = TrainerEngine.adjust(base, history: makeHistory(), today: light, now: now, trigger: .lightWeek(light))
        let done = history(of: plan, until: wednesday)
        let friday = wednesday.adding(days: 2)
        let swapped = TrainerEngine.swapWorkouts(plan, friday, friday.adding(days: -1), now: now)
        let (preference, structure) = movedStructure
        let edited = TrainerEngine.changeDays(swapped, preference: preference, structure: structure, history: done, today: wednesday, now: now)
        #expect(week(edited) == week(swapped))

        var full = done
        full.runs += history(of: edited, until: nextWeek.adding(days: -1)).runs.filter { $0.day > wednesday }
        let index = try #require(edited.weeks.first { $0.start == week }).index
        let calm = TrainerEngine.adjust(edited, history: full, today: nextWeek, now: now, trigger: .weekEnded(index))
        for offset in 1...60 {
            let day = nextWeek.adding(days: -offset)
            full.sleepSeconds[day] = offset <= 7 ? 20_000 : 28_000 + offset % 3 * 60
            full.restingHeartRate[day] = offset <= 7 ? 56 : 48 + offset % 2
        }
        let closed = TrainerEngine.adjust(edited, history: full, today: nextWeek, now: now, trigger: .weekEnded(index))

        #expect(closed.calmWeeks == [nextWeek])
        let normal = try #require(calm.weeks.first { $0.start == nextWeek })
        let lighter = try #require(closed.weeks.first { $0.start == nextWeek })
        #expect(lighter.targetMeters == TrainerEngine.roundKilometers(normal.targetMeters * 0.9))
        #expect(week(closed) == week(swapped))
        #expect(closed.workouts.first { $0.day >= nextWeek && $0.kind == .long }?.day == nextWeek.adding(days: 6))
    }
}
