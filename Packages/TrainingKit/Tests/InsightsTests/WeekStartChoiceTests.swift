import Foundation
import Testing
import TrainingCore
@testable import Insights

@Suite struct WeekStartChoiceTests {
    @Test func sundayStartKeepsTheSamePlanDays() {
        let mondayPlan = WeekStart.$scoped.withValue(.monday) { makePlan() }
        let sundayPlan = WeekStart.$scoped.withValue(.sunday) { makePlan() }

        #expect(sundayPlan.workouts.map(\.day) == mondayPlan.workouts.map(\.day))
        #expect(sundayPlan.workouts.map(\.kind) == mondayPlan.workouts.map(\.kind))
        #expect(sundayPlan.weeks.map(\.start) == mondayPlan.weeks.map(\.start))
        #expect(sundayPlan.weeks.allSatisfy { $0.start.isoWeekday == 1 })
    }

    @Test func groupingBySundayWeeksNeitherLosesNorDuplicatesWorkouts() {
        let plan = makePlan()
        let grouped = WeekStart.$scoped.withValue(.sunday) { Dictionary(grouping: plan.workouts) { $0.day.weekStart } }

        #expect(grouped.values.reduce(0) { $0 + $1.count } == plan.workouts.count)
        #expect(Set(grouped.values.flatMap { $0.map(\.day) }) == Set(plan.workouts.map(\.day)))
        #expect(grouped.keys.allSatisfy { $0.isoWeekday == 7 })
    }

    @Test func strengthTallyFindsTheSameDaysInASundayWeek() {
        let sunday = Day(iso: "2026-11-15")!
        let sessions = [
            TrainerStrengthSession(weekday: 3, group: .lower, legLoad: .heavy, name: "MMII", source: .mfit),
            TrainerStrengthSession(weekday: 7, group: .core, legLoad: .light, name: "Mob", source: .trainer),
        ]
        let done: Set<Day> = [Day(iso: "2026-11-18")!, sunday]

        #expect(StrengthTally.week(start: sunday, sessions: sessions, doneDays: done) == [
            StrengthSourceTally(source: .mfit, done: 1, planned: 1),
            StrengthSourceTally(source: .trainer, done: 1, planned: 1),
        ])
    }

    @Test func weekdayNamesDoNotDependOnTheChoice() {
        let wednesday = Day(iso: "2026-11-18")!

        WeekStart.$scoped.withValue(.sunday) {
            #expect(TrainerEngineText.weekdayName(wednesday) == "quarta")
            #expect(wednesday.isoWeekday == 3)
        }
    }

    @Test func weekTotalsFollowTheChosenStart() {
        let sundayWeek = WeekStart.$scoped.withValue(.sunday) { StrengthHistory.weeklyCounts([Day(iso: "2026-11-15")!], weeks: 1, today: Day(iso: "2026-11-18")!) }
        let mondayWeek = WeekStart.$scoped.withValue(.monday) { StrengthHistory.weeklyCounts([Day(iso: "2026-11-15")!], weeks: 1, today: Day(iso: "2026-11-18")!) }

        #expect(sundayWeek == [1])
        #expect(mondayWeek == [0])
    }
}

@Suite struct TrainerPlanWeeksTests {
    @Test func displayedWeekMapsToThePlanWeekWithMostDays() {
        let plan = makePlan()
        let first = plan.weeks[1]

        #expect(plan.week(displayedFrom: first.start)?.index == first.index)
        #expect(plan.week(displayedFrom: first.start.adding(days: -1))?.index == first.index)
    }

    @Test func plannedMetersFollowTheChosenWeek() {
        let plan = makePlan()
        let monday = plan.plannedMetersByWeek(startingOn: .monday)
        let sunday = plan.plannedMetersByWeek(startingOn: .sunday)

        #expect(monday[plan.weeks[0].start] == plan.weeks[0].plannedMeters)
        #expect(sunday.keys.allSatisfy { $0.isoWeekday == 7 })
        #expect(sunday.values.reduce(0, +) == plan.workouts.reduce(0) { $0 + $1.totalMeters })
    }
}
