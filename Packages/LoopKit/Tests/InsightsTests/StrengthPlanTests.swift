import Foundation
import Testing
import LoopCore
@testable import Insights

struct StrengthPlanTests {
    private func session(_ weekday: Int) -> TrainerStrengthSession {
        TrainerStrengthSession(weekday: weekday, group: .upper, legLoad: .light, name: "Superior")
    }

    private func plan(start: String, validity: StrengthPlanValidity, weekdays: [Int] = [2, 4]) -> StrengthPlan {
        StrengthPlan(objective: .strength, sessions: weekdays.map(session), start: Day(iso: start)!, validity: validity, builder: .trainer)
    }

    @Test func weeks_8_from_tue_24_11_ends_mon_18_01_with_16_sessions() {
        let value = plan(start: "2026-11-24", validity: .weeks(8))
        #expect(value.end == Day(iso: "2027-01-18")!)
        #expect(value.plannedCount() == 16)
        #expect(value.lastSessionDay() == Day(iso: "2027-01-14")!)
    }

    @Test func until_date_end_is_the_date() {
        let value = plan(start: "2026-11-24", validity: .untilDate(Day(iso: "2026-12-20")!))
        #expect(value.end == Day(iso: "2026-12-20")!)
    }

    @Test func until_race_ends_day_before_race() {
        let value = plan(start: "2026-11-24", validity: .untilRace(raceId: "r", raceDay: Day(iso: "2027-03-14")!))
        #expect(value.end == Day(iso: "2027-03-13")!)
    }

    @Test func inactive_after_end() {
        let value = plan(start: "2026-11-24", validity: .weeks(1))
        #expect(value.isActive(on: Day(iso: "2026-11-24")!))
        #expect(value.isActive(on: Day(iso: "2026-11-30")!))
        #expect(!value.isActive(on: Day(iso: "2026-12-01")!))
        #expect(!value.isActive(on: Day(iso: "2026-11-23")!))
    }
}

struct StrengthPlanProgressTests {
    private func session(_ weekday: Int) -> TrainerStrengthSession {
        TrainerStrengthSession(weekday: weekday, group: .mobility, legLoad: .light, name: "Mobilidade")
    }

    private func plan(start: String, validity: StrengthPlanValidity, weekdays: [Int] = [2, 4]) -> StrengthPlan {
        StrengthPlan(objective: .mobility, sessions: weekdays.map(session), start: Day(iso: start)!, validity: validity, builder: .trainer)
    }

    @Test func repeat_plan_starts_next_training_day_same_duration() {
        var ended = plan(start: "2026-11-24", validity: .weeks(8))
        ended.endedNotifiedAt = .now
        let repeated = ended.repeated(after: Day(iso: "2027-01-22")!)
        #expect(repeated.start == Day(iso: "2027-01-26")!)
        #expect(repeated.validity == .weeks(8))
        #expect(repeated.sessions.map(\.weekday) == [2, 4])
        #expect(repeated.objective == .mobility)
        #expect(repeated.id != ended.id)
        #expect(repeated.endedNotifiedAt == nil)
        #expect(!repeated.migrated)

        let dated = plan(start: "2026-11-24", validity: .untilDate(Day(iso: "2026-12-07")!))
        let again = dated.repeated(after: Day(iso: "2026-12-10")!)
        #expect(again.start == Day(iso: "2026-12-15")!)
        #expect(again.validity == .untilDate(Day(iso: "2026-12-28")!))

        let race = plan(start: "2026-11-24", validity: .untilRace(raceId: "r", raceDay: Day(iso: "2026-12-08")!))
        let raceAgain = race.repeated(after: Day(iso: "2026-12-08")!)
        #expect(raceAgain.start == Day(iso: "2026-12-10")!)
        #expect(raceAgain.validity == .untilDate(Day(iso: "2026-12-23")!))
    }

    @Test func week_and_done_count_follow_validity() {
        let value = plan(start: "2026-11-24", validity: .weeks(8))
        #expect(value.totalWeeks == 8)
        #expect(value.week(on: Day(iso: "2026-12-08")!) == 3)
        #expect(value.week(on: Day(iso: "2026-11-01")!) == 1)
        #expect(value.week(on: Day(iso: "2027-03-01")!) == 8)
        let done = [Day(iso: "2026-11-24")!: 1, Day(iso: "2026-11-25")!: 1, Day(iso: "2026-11-26")!: 1, Day(iso: "2026-11-17")!: 1]
        #expect(value.doneCount(done: done) == 2)
    }

    @Test func teacher_sessions_do_not_count_for_the_plan() {
        let value = plan(start: "2026-11-23", validity: .weeks(4), weekdays: [5])
        let teacher = [1, 3].map { TrainerStrengthSession(weekday: $0, group: .upper, legLoad: .light, name: "Sup", source: .mfit) }
        let monday = Day(iso: "2026-11-23")!
        let done = Dictionary(uniqueKeysWithValues: (0..<4).flatMap { week in [0, 2].map { (monday.adding(days: week * 7 + $0), 1) } })
        #expect(value.plannedCount() == 4)
        #expect(value.doneCount(done: done, mfit: teacher) == 0)
        #expect(value.doneCount(done: done.merging([monday.adding(days: 4): 1]) { $1 }, mfit: teacher) == 1)
        let paused = MFITPauses(items: [MFITPause(start: monday, end: monday.adding(days: 6))])
        #expect(value.doneCount(done: done, mfit: teacher, pauses: paused) == 1)
    }

    @Test func week_sessions_respect_start_and_end() {
        let value = plan(start: "2026-11-25", validity: .weeks(1), weekdays: [1, 5])
        #expect(value.sessions(weekStarting: Day(iso: "2026-11-23")!).map(\.weekday) == [5])
        #expect(value.sessions(weekStarting: Day(iso: "2026-11-30")!).map(\.weekday) == [1])
        #expect(value.sessions(weekStarting: Day(iso: "2026-12-07")!).isEmpty)
        #expect(value.sessions(weekStarting: Day(iso: "2026-11-22")!).map(\.weekday) == [5])
    }

    @Test func three_days_before_the_race_have_no_planned_session() {
        let race = Day(iso: "2026-12-13")!
        let untilRace = plan(start: "2026-11-30", validity: .untilRace(raceId: "r", raceDay: race), weekdays: [2, 5])
        #expect(untilRace.plannedCount() == 3)
        #expect(untilRace.lastSessionDay() == Day(iso: "2026-12-08")!)
        let weeks = plan(start: "2026-11-30", validity: .weeks(2), weekdays: [2, 5])
        #expect(weeks.plannedCount() == 4)
        #expect(weeks.plannedCount(raceDay: race) == 3)
    }

    @Test func first_session_day_is_inclusive() {
        #expect(StrengthPlan.firstSessionDay(weekdays: [2, 4], from: Day(iso: "2026-11-20")!) == Day(iso: "2026-11-24")!)
        #expect(StrengthPlan.firstSessionDay(weekdays: [2, 4], from: Day(iso: "2026-11-24")!) == Day(iso: "2026-11-24")!)
        #expect(StrengthPlan.firstSessionDay(weekdays: [], from: Day(iso: "2026-11-24")!) == nil)
    }
}
