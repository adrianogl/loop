import Testing
import LoopCore
@testable import Insights

@Suite struct StrengthTallyTests {
    @Test func countsDoneAndPlannedPerSource() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [
            TrainerStrengthSession(weekday: 1, group: .upper, legLoad: .light, name: "Sup", source: .mfit),
            TrainerStrengthSession(weekday: 2, group: .core, legLoad: .light, name: "Mob", source: .trainer),
            TrainerStrengthSession(weekday: 3, group: .lower, legLoad: .heavy, name: "MMII", source: .mfit),
            TrainerStrengthSession(weekday: 4, group: .core, legLoad: .light, name: "Mob", source: .trainer),
        ]
        let done = [monday: 1, monday.adding(days: 1): 1, monday.adding(days: 2): 1]
        let tally = StrengthTally.week(start: monday, sessions: sessions, done: done)
        #expect(tally == [
            StrengthSourceTally(source: .mfit, done: 2, planned: 2),
            StrengthSourceTally(source: .trainer, done: 1, planned: 2),
        ])
    }

    @Test func mfitTakesTheDaysThePlanCannotUseFirst() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [
            TrainerStrengthSession(weekday: 1, group: .core, legLoad: .light, name: "Mob", source: .trainer),
            TrainerStrengthSession(weekday: 5, group: .upper, legLoad: .light, name: "Sup", source: .mfit),
        ]
        let tally = StrengthTally.week(
            start: monday, sessions: sessions, done: [monday.adding(days: 1): 1, monday.adding(days: 5): 1], isPlanActive: { $0 <= monday.adding(days: 2) }
        )
        #expect(tally.map(\.done) == [1, 1])
    }

    @Test func twoSessionsOnOneDayNeedTwoActivities() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [
            TrainerStrengthSession(weekday: 1, group: .core, legLoad: .light, name: "Mob", source: .trainer),
            TrainerStrengthSession(weekday: 1, group: .upper, legLoad: .light, name: "Sup", source: .mfit),
        ]
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [monday: 1]) == [
            StrengthSourceTally(source: .mfit, done: 1, planned: 1),
            StrengthSourceTally(source: .trainer, done: 0, planned: 1),
        ])
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [monday: 2]).map(\.done) == [1, 1])
    }

    @Test func twoActivitiesOnADayWithOneSessionCountOnce() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [1, 3].map { TrainerStrengthSession(weekday: $0, group: .core, legLoad: .light, name: "Mob", source: .trainer) }
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [monday: 2]).map(\.done) == [1])
    }

    @Test func activityOutsideThePlanDoesNotCountForThePlan() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [TrainerStrengthSession(weekday: 5, group: .core, legLoad: .light, name: "Mob", source: .trainer)]
        let start = monday.adding(days: 2)
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [monday: 1], isPlanActive: { $0 >= start }).map(\.done) == [0])
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [start: 1], isPlanActive: { $0 >= start }).map(\.done) == [1])
    }

    @Test func skipsSourcesWithoutSessions() {
        let monday = Day(iso: "2026-11-16")!
        let sessions = [TrainerStrengthSession(weekday: 2, group: .core, legLoad: .light, name: "Mob", source: .trainer)]
        #expect(StrengthTally.week(start: monday, sessions: sessions, done: [:]) == [StrengthSourceTally(source: .trainer, done: 0, planned: 1)])
    }
}
