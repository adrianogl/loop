import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct TrainerNextPlanTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)
    private let empty = TrainerHistory(runs: [])

    private func cycle(continuous: Bool = true) -> TrainerTarget {
        TrainerTarget(kind: .text, name: "Performance", cycle: TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        ))
    }

    private func race(_ day: Day) -> TrainerTarget {
        TrainerTarget(kind: .race, name: "Prova", raceId: UUID(), date: day, distanceMeters: 21_097.5)
    }

    private let openPace = TrainerTarget(kind: .paceDistance, name: "10 km", distanceMeters: 10_000, goalPace: 240)

    private func plan(_ target: TrainerTarget, start: Day? = nil) -> TrainerPlan {
        TrainerEngine.create(
            target: target, structure: TrainerEngine.suggestedStructure(days), strength: [], history: empty, today: monday, now: now,
            startMeters: 60_000, peakMeters: 72_000, dayPreference: days, paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: start
        )
    }

    private func next(_ target: TrainerTarget, start: Day, from plan: TrainerPlan) -> TrainerNextPlan {
        TrainerNextPlan(
            start: start, target: target, structure: plan.structure, dayPreference: days, startMeters: 50_000, peakMeters: 65_000,
            paceOverrides: plan.paceOverrides
        )
    }

    private func running(_ source: TrainerPlan, weeks: Int) -> (plan: TrainerPlan, history: TrainerHistory) {
        var current = source
        var history = empty
        for index in 1...weeks {
            let week = current.weeks.first { $0.index == index }!
            let end = week.start.adding(days: 6)
            for workout in current.workouts where workout.day >= week.start && workout.day <= end && workout.totalMeters > 0 {
                history.runs.append(TrainerRun(
                    activityId: Int64(history.runs.count + 1), day: workout.day, meters: workout.totalMeters, seconds: workout.totalMeters * 0.3,
                    kind: workout.kind == .long ? .long : .easy
                ))
            }
            guard index < weeks else { break }
            current = TrainerEngine.adjust(current, history: history, today: end.adding(days: 1), now: now, trigger: .weekEnded(index))
        }
        return (current, history)
    }

    private func expectSound(_ plan: TrainerPlan) {
        #expect(Set(plan.weeks.map(\.start)).count == plan.weeks.count)
        #expect(Set(plan.weeks.map(\.index)).count == plan.weeks.count)
        #expect(Set(plan.workouts.map(\.day)).count == plan.workouts.count)
        #expect(plan.ownWeeks.map(\.index) == Array(1...max(plan.weekCount, 1)))
    }

    private func changes(_ plan: TrainerPlan, today: Day, history: TrainerHistory) -> [TrainerPlan] {
        [.edited(TrainerEdit(peakMeters: 75_000)), .strengthChanged].map {
            TrainerEngine.adjust(plan, history: history, today: today, now: now, trigger: $0)
        }
    }

    @Test(arguments: [0, 2]) func planWaitingToStartKeepsItsDates(offset: Int) {
        let start = monday.adding(days: 21 + offset)
        for target in [cycle(), race(monday.adding(days: 7 * 14 + 6)), openPace] {
            let waiting = plan(target, start: start)
            for changed in changes(waiting, today: monday, history: empty) {
                expectSound(changed)
                let rolling = target == openPace ? 1 : 0
                #expect(changed.weekCount - waiting.weekCount <= rolling)
                #expect(Array(changed.weeks.map(\.start).prefix(waiting.weeks.count)) == waiting.weeks.map(\.start))
                #expect(Array(changed.workouts.map(\.day).prefix(waiting.workouts.count)) == waiting.workouts.map(\.day))
            }
        }
    }

    @Test func raceAfterACycleKeepsItsOwnWeeks() {
        let (old, history) = running(plan(cycle()), weeks: 6)
        let start = monday.adding(days: 42)
        var waiting = old
        waiting.next = next(race(start.adding(days: 7 * 11 + 6)), start: start, from: old)

        let started = TrainerEngine.startingNextPlan(waiting, history: history, today: start, now: now)
        expectSound(started)
        #expect(started.weekCount == 12)
        let closed = TrainerEngine.adjust(started, history: history, today: start.adding(days: 7), now: now, trigger: .weekEnded(1))
        for plan in [closed] + changes(started, today: start, history: history) {
            expectSound(plan)
            #expect(plan.weeks.map(\.start) == started.weeks.map(\.start))
            #expect(plan.ownWeeks.map(\.phase) == started.ownWeeks.map(\.phase))
            #expect(plan.workouts.map(\.day).max() == started.workouts.map(\.day).max())
        }
    }

    @Test func openPaceAfterACycleIsReviewedFromItsOwnStart() {
        let (old, history) = running(plan(cycle()), weeks: 6)
        let start = monday.adding(days: 42)
        var waiting = old
        waiting.next = next(openPace, start: start, from: old)
        let started = TrainerEngine.startingNextPlan(waiting, history: history, today: start, now: now)

        #expect(TrainerEngine.cycleReview(plan: started, history: history, today: start.adding(days: 42)) == nil)
        #expect(TrainerEngine.cycleReview(plan: started, history: history, today: start.adding(days: 84))?.first == start)
    }

    @Test func theNewPlanDoesNotInheritTheFinishedBadge() throws {
        let (old, history) = running(plan(cycle(continuous: false)), weeks: 12)
        let saturday = monday.adding(days: 82)
        let start = monday.adding(days: 84)
        var waiting = old
        waiting.next = next(cycle(), start: start, from: old)
        waiting = TrainerEngine.adjust(waiting, history: history, today: saturday, now: now, trigger: .weekEnded(12))
        let review = try #require(TrainerEngine.finishingReview(waiting, history: history, today: saturday, nextStart: start))
        let earned = try #require(PlanBadges.finished(waiting, doneShare: review.doneShare, nextStart: start, today: saturday))
        #expect(earned.title == "Plano concluído" && earned.day == saturday)
        #expect(PlanBadges.finished(waiting, doneShare: 0.5, nextStart: start, today: saturday) == nil)
        #expect(PlanBadges.finished(waiting, doneShare: 1, nextStart: saturday, today: saturday) == nil)

        let started = TrainerEngine.startingNextPlan(waiting, history: history, today: saturday, now: now)
        #expect(PlanBadges.blockKey(started) == earned.block)
        let board = PlanBadges.board(plan: started, history: history, strength: .none, records: [], stored: [earned], today: start)
        let done = board.badges.filter { $0.kind == .planDone }
        #expect(done.filter { $0.earned != nil }.map(\.title) == ["Plano concluído"])
        #expect(done.filter { $0.earned == nil }.map(\.isOpen) == [true])
    }

    @Test func startingOnTheSaturdayCloseKeepsTheClosedWeek() {
        let (old, history) = running(plan(cycle(continuous: false)), weeks: 12)
        let saturday = monday.adding(days: 82)
        let start = monday.adding(days: 84)
        for target in [cycle(), race(start.adding(days: 7 * 11 + 6)), openPace] {
            var waiting = old
            waiting.next = next(target, start: start, from: old)
            waiting = TrainerEngine.adjust(waiting, history: history, today: saturday, now: now, trigger: .weekEnded(12))
            #expect(TrainerEngine.isNextPlanDue(waiting, today: saturday))
            let review = TrainerEngine.finishingReview(waiting, history: history, today: saturday, nextStart: start)
            #expect(review?.weeks.count == 12)

            let started = TrainerEngine.startingNextPlan(waiting, history: history, today: saturday, now: now)
            let sunday = started.workouts.first { $0.day == start.adding(days: -1) }
            for plan in [started] + changes(started, today: saturday, history: history) {
                expectSound(plan)
                #expect(plan.firstDay == start)
                #expect(plan.week(covering: saturday)?.number == 12)
                #expect(plan.workouts.first { $0.day == start.adding(days: -1) } == sunday)
            }
        }
    }

    @Test func continuousCycleRenewsAfterALongAbsence() {
        let (old, history) = running(plan(cycle()), weeks: 12)
        let today = monday.adding(days: 84 + 35)
        #expect(TrainerEngine.pendingTriggers(old, history: history, today: today).contains(.weekEnded(12)))
        let renewed = TrainerEngine.adjust(old, history: history, today: today, now: now, trigger: .weekEnded(12))
        expectSound(renewed)
        #expect(renewed.cycleNumber == 2)
        #expect(renewed.week(covering: today)?.number == 6)
    }

    @Test func performanceNeedsEvidenceToRaiseThePeak() {
        let (old, history) = running(plan(cycle()), weeks: 12)
        let renewed = TrainerEngine.adjust(old, history: history, today: monday.adding(days: 84), now: now, trigger: .weekEnded(12))
        #expect(renewed.cycleRecords.last?.verdict == .keep)
        #expect(renewed.peakMeters == old.peakMeters)
    }

    @Test func editingAfterTheSaturdayCloseKeepsTheEntryWeek() {
        let (old, history) = running(plan(cycle(continuous: false)), weeks: 12)
        let saturday = monday.adding(days: 82)
        let wednesday = monday.adding(days: 86)
        for target in [cycle(), race(monday.adding(days: 84 + 7 * 11 + 6)), openPace] {
            var waiting = old
            waiting.next = next(target, start: wednesday, from: old)
            waiting = TrainerEngine.adjust(waiting, history: history, today: saturday, now: now, trigger: .weekEnded(12))
            let started = TrainerEngine.startingNextPlan(waiting, history: history, today: saturday, now: now)
            for day in [saturday, saturday.adding(days: 1), monday.adding(days: 84)] {
                for changed in changes(started, today: day, history: history) {
                    expectSound(changed)
                    #expect(changed.firstDay == started.firstDay)
                    #expect(changed.workouts.filter { $0.day < wednesday } == started.workouts.filter { $0.day < wednesday })
                }
            }
        }
    }

    @Test func daysBeforeTheStartAreNotFilled() {
        let wednesday = monday.adding(days: 2)
        for target in [cycle(), race(monday.adding(days: 83)), openPace] {
            let waiting = plan(target, start: wednesday)
            #expect(waiting.startsOn == wednesday)
            #expect(TrainerEngine.fillMissingWeeks(waiting, history: empty, today: monday) == nil)
            #expect(TrainerEngine.fillMissingWeeks(waiting, history: empty, today: wednesday) == nil)
        }
    }

    @Test func closingTheOldWeekLateKeepsItsLastDays() {
        let (old, history) = running(plan(cycle()), weeks: 6)
        let today = monday.adding(days: 42)
        let thursday = today.adding(days: 3)
        for target in [cycle(), race(today.adding(days: 7 * 11 + 6)), openPace] {
            var waiting = old
            waiting.next = next(target, start: thursday, from: old)
            let started = TrainerEngine.startingNextPlan(waiting, history: history, today: today, now: now)
            var closed = started
            for trigger in TrainerEngine.pendingTriggers(started, history: history, today: today) {
                closed = TrainerEngine.adjust(closed, history: history, today: today, now: now, trigger: trigger)
            }
            #expect(closed.versions.count > started.versions.count)
            for plan in [closed] + changes(closed, today: today, history: history) {
                expectSound(plan)
                #expect(plan.workouts.filter { $0.day < thursday } == old.workouts.filter { $0.day < thursday })
            }
        }
    }

    @Test func endedPlanLeavesNoWorkoutsBehind() {
        let (old, history) = running(plan(cycle()), weeks: 4)
        let ended = monday.adding(days: 24)
        let start = monday.adding(days: 49)
        var waiting = old
        waiting.endedOn = ended
        waiting.next = next(cycle(), start: start, from: old)
        let started = TrainerEngine.startingNextPlan(waiting, history: history, today: start, now: now)
        expectSound(started)
        #expect(started.firstDay == start)
        #expect(started.workouts.filter { $0.day < start }.map(\.day).max() == ended)
        #expect(started.weeks.filter { $0.start < start }.count == 4)
    }

    @Test func raceAfterARenewedCycleCountsOnlyItsOwnWeeks() {
        let (old, history) = running(plan(cycle()), weeks: 12)
        let today = monday.adding(days: 84)
        let renewed = TrainerEngine.adjust(old, history: history, today: today, now: now, trigger: .weekEnded(12))
        let edited = TrainerEngine.adjust(
            renewed, history: history, today: today, now: now, trigger: .edited(TrainerEdit(target: race(today.adding(days: 7 * 11 + 6))))
        )
        expectSound(edited)
        #expect(edited.weekCount == 12)
        #expect(edited.week(covering: today)?.number == 1)
        #expect(edited.cycleRecords.isEmpty)
        #expect(edited.workouts.contains { $0.kind == .race })
    }

    @Test func raceChosenDuringTheEntryDaysTakesTheWeek() {
        let wednesday = monday.adding(days: 2)
        let entering = plan(cycle(), start: wednesday)
        let edited = TrainerEngine.adjust(
            entering, history: empty, today: wednesday, now: now, trigger: .edited(TrainerEdit(target: race(monday.adding(days: 83))))
        )
        expectSound(edited)
        #expect(edited.weekCount == 12)
        #expect(edited.week(covering: wednesday)?.number == 1)
    }

    @Test func startDaySurvivesSaving() throws {
        let waiting = plan(cycle(), start: monday.adding(days: 2))
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(waiting))
        #expect(decoded.startsOn == monday.adding(days: 2))
    }

    @Test(arguments: [TrainerRequestCategory.pain, .travel]) func requestsReachTheDaysBeforeTheStart(category: TrainerRequestCategory) {
        let (old, history) = running(plan(cycle()), weeks: 6)
        let today = monday.adding(days: 42)
        let thursday = today.adding(days: 3)
        let request = TrainerRequest(category: category, text: "", from: today, until: today.adding(days: 4))
        for target in [cycle(), race(today.adding(days: 7 * 11 + 6)), openPace] {
            var waiting = old
            waiting.next = next(target, start: thursday, from: old)
            let started = TrainerEngine.startingNextPlan(waiting, history: history, today: today, now: now)
            let changed = TrainerEngine.adjust(started, history: history, today: today, now: now, trigger: .request(request))
            expectSound(changed)
            let period = changed.workouts.filter { $0.day >= today && $0.day <= today.adding(days: 4) }
            #expect(period.count == 5)
            #expect(started.workouts.contains { $0.day >= today && $0.day < thursday && $0.kind == .threshold })
            #expect(!period.contains { [.threshold, .vo2max, .long].contains($0.kind) })
            if category == .pain {
                for workout in period where workout.day < thursday {
                    #expect(workout.totalMeters < started.workouts.first { $0.day == workout.day }!.totalMeters)
                }
            }
            #expect(changed.workouts.filter { $0.day < today } == started.workouts.filter { $0.day < today })
        }
    }

    @Test func painBeforeAMondayStartReducesThePendingLong() {
        let (old, history) = running(plan(cycle(continuous: false)), weeks: 12)
        let saturday = monday.adding(days: 82)
        var waiting = old
        waiting.next = next(cycle(), start: monday.adding(days: 84), from: old)
        let pending = TrainerHistory(runs: history.runs.filter { $0.day < saturday })
        waiting = TrainerEngine.adjust(waiting, history: pending, today: saturday, now: now, trigger: .weekEnded(12))
        let started = TrainerEngine.startingNextPlan(waiting, history: pending, today: saturday, now: now)
        let changed = TrainerEngine.adjust(
            started, history: pending, today: saturday, now: now,
            trigger: .request(TrainerRequest(category: .pain, text: "", from: saturday, until: saturday.adding(days: 2)))
        )
        expectSound(changed)
        let before = started.workouts.first { $0.day == saturday }!
        #expect(before.kind == .long)
        #expect(changed.workouts.first { $0.day == saturday }!.totalMeters < before.totalMeters)
    }
}
