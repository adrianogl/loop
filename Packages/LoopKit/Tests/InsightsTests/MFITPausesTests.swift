@testable import Insights
import LoopCore
import Testing

@Suite struct MFITPausesTests {
    private let monday = Day(year: 2026, month: 12, day: 21)

    @Test func pauseCoversItsWholeFirstWeekUntilTheReturnDay() {
        let pauses = MFITPauses.none.pausing(from: monday.adding(days: 1), until: monday.adding(days: 11))
        #expect(!pauses.covers(monday.adding(days: -1)))
        #expect(pauses.covers(monday))
        #expect(pauses.covers(monday.adding(days: 10)))
        #expect(!pauses.covers(monday.adding(days: 11)))
        #expect(pauses.current(on: monday.adding(days: 11)) == nil)
    }

    @Test func changingTheReturnDayKeepsTheStart() {
        let pauses = MFITPauses.none.pausing(from: monday, until: monday.adding(days: 7)).pausing(from: monday.adding(days: 2), until: nil)
        #expect(pauses.items == [MFITPause(start: monday, end: nil)])
        #expect(pauses.covers(monday.adding(days: 100)))
    }

    @Test func resumingClosesThePauseAndSameDayResumeDropsIt() {
        let pauses = MFITPauses.none.pausing(from: monday, until: nil)
        #expect(pauses.resuming(on: monday) == .none)
        let resumed = pauses.resuming(on: monday.adding(days: 9))
        #expect(resumed.items == [MFITPause(start: monday, end: monday.adding(days: 9))])
        #expect(resumed.covers(monday.adding(days: 8)))
        #expect(!resumed.covers(monday.adding(days: 9)))
    }

    @Test func pausedDaysLeaveThePlannedStrength() {
        let sessions = [1, 3, 5].map { TrainerStrengthSession(weekday: $0, group: .upper, legLoad: .light, name: "S", source: .mfit) }
        let pauses = MFITPauses.none.pausing(from: monday.adding(days: 1), until: monday.adding(days: 11))
        let schedule = PlanStrengthSchedule(mfit: sessions, plan: nil, pauses: pauses)
        let planned = [-7, 0, 7, 14].map { offset in
            PlanStreak.strengthPlanned(schedule, days: (0..<7).map { monday.adding(days: offset + $0) })
        }
        #expect(planned == [3, 0, 1, 3])
    }
}
