import Foundation
import Testing
import TrainingCore
@testable import Insights

@Suite struct TrainerWeekFocusTests {
    private let monday = Day(year: 2026, month: 12, day: 7)

    private var weeks: [Day] { (0..<4).map { monday.adding(days: 7 * ($0 - 1)) } }

    @Test func openWorkoutKeepsWeekOpen() {
        #expect(!TrainerEngine.isWeekClosed([(.easy, .done), (.long, .planned), (.off, .planned)]))
        #expect(!TrainerEngine.isWeekClosed([(.easy, .done), (.threshold, .today)]))
    }

    @Test func doneOrMissedClosesWeek() {
        #expect(TrainerEngine.isWeekClosed([(.easy, .done), (.threshold, .missed), (.long, .partial), (.off, .planned)]))
    }

    @Test func optionalDayDoesNotHoldWeek() {
        #expect(TrainerEngine.isWeekClosed([(.long, .done), (.optionalEasy, .planned)]))
    }

    @Test func focusIsCurrentWeekWhileOpen() {
        #expect(TrainerEngine.focusWeek(starts: weeks, current: monday, closed: []) == monday)
    }

    @Test func focusMovesToNextWeekWhenCurrentCloses() {
        #expect(TrainerEngine.focusWeek(starts: weeks, current: monday, closed: [monday]) == monday.adding(days: 7))
    }

    @Test func focusStaysOnLastWeekOfPlan() {
        let last = weeks.last!
        #expect(TrainerEngine.focusWeek(starts: weeks, current: last, closed: [last]) == last)
    }

    @Test func focusIsFirstWeekBeforePlanStarts() {
        let later = Array(weeks.dropFirst(2))
        #expect(TrainerEngine.focusWeek(starts: later, current: monday, closed: []) == later.first)
    }

    @Test func focusIsLastWeekAfterPlanEnds() {
        #expect(TrainerEngine.focusWeek(starts: weeks, current: monday.adding(days: 70), closed: []) == weeks.last)
    }
}
