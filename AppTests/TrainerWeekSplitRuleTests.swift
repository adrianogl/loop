import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@Suite struct TrainerWeekSplitRuleTests {
    @Test func openMenuLeavesTheWorkoutInOneColumn() {
        let needed = TrainerWeekSplitRule.twoColumnsWidth(inSplit: true)
        func detail(_ width: CGFloat) -> CGFloat { width - TrainerWeekSplitRule.paneWidth(width) - BrandConstants.screenPadding * 2 - 1 }
        #expect(detail(1_590) >= needed)
        #expect(detail(1_270) < needed)
        #expect(TrainerWeekSplitRule.twoColumnsWidth(inSplit: false) == DSTwoColumnsConstants.minimumWidth)
    }

    private typealias R = TrainerWeekSplitRule
    private static let monday = Day(year: 2026, month: 12, day: 28)

    private static func row(_ offset: Int, _ kind: TrainerDayKind) -> TrainerDayRow {
        TrainerDayRow(
            workout: TrainerWorkout(day: monday.adding(days: offset), kind: kind, title: "", totalMeters: 10_000, steps: [], rationale: ""), status: .planned, run: nil,
            isChanged: false
        )
    }

    private static let entries: [TrainerWeekEntry] = [.workout(.planned(row(0, .easy))), .workout(.planned(row(1, .off))), .workout(.planned(row(2, .threshold)))]

    private func selection(_ chosen: TrainerRoute?, today: Int, next: Int? = nil, closed: Day? = nil) -> TrainerRoute? {
        R.selection(chosen, entries: Self.entries, today: Self.monday.adding(days: today), next: next.map { Self.monday.adding(days: $0).iso }, closed: closed)
    }

    @Test func splitNeedsWidthRegularClassAndAWeek() {
        #expect(R.isSplit(width: 1_590, isRegular: true, hasWeek: true))
        #expect(R.isSplit(width: 1_192, isRegular: true, hasWeek: true))
        #expect(!R.isSplit(width: 795, isRegular: true, hasWeek: true))
        #expect(!R.isSplit(width: 1_590, isRegular: false, hasWeek: true))
        #expect(!R.isSplit(width: 1_590, isRegular: true, hasWeek: false))
    }

    @Test func detailAlwaysFitsTwoColumns() {
        for width in stride(from: TrainerWeekPaneConstants.splitMinimumWidth, through: 1_600, by: 25) {
            let detail = width - R.paneWidth(width) - TrainerWeekPaneConstants.dividerWidth - BrandConstants.screenPadding * 2
            #expect(detail >= DSTwoColumnsConstants.minimumWidth)
        }
    }

    @Test func opensOnTodayAndSkipsTheRestDayToTheNextWorkout() {
        #expect(selection(nil, today: 0, next: 0) == .day("2026-12-28"))
        #expect(selection(nil, today: 1, next: 2) == .day("2026-12-30"))
        #expect(selection(nil, today: 1) == .day("2026-12-29"))
        #expect(selection(nil, today: -1, next: 0) == .day("2026-12-28"))
        #expect(R.selection(nil, entries: [], today: Self.monday, next: nil, closed: nil) == nil)
    }

    @Test func choiceOutsideTheWeekFallsBackToToday() {
        #expect(selection(.day("2026-12-30"), today: 0) == .day("2026-12-30"))
        #expect(selection(.day("2026-12-20"), today: 0) == .day("2026-12-28"))
        #expect(selection(.workout(9), today: 0) == .day("2026-12-28"))
    }

    @Test func choiceIsValidOnlyOnTheDayItWasMade() {
        let choice = TrainerPlanChoice(route: .day("2026-12-30"), day: Self.monday)
        #expect(R.route(choice, today: Self.monday) == .day("2026-12-30"))
        #expect(R.route(choice, today: Self.monday.adding(days: 1)) == nil)
        #expect(R.route(nil, today: Self.monday) == nil)
    }

    @Test func closedWeekOpensBesideOnlyWhileItIsShown() {
        let closed = Self.monday.adding(days: -7)
        #expect(selection(.week(closed.iso), today: 0, closed: closed) == .week(closed.iso))
        #expect(selection(.week(closed.iso), today: 0) == .day("2026-12-28"))
    }

    @Test func onlyWorkoutsOfTheShownWeekOpenInsideThePlan() {
        #expect(R.opensInPlan(.day("2026-12-31"), runDay: nil, week: Self.monday))
        #expect(R.opensInPlan(.strengthDay("2026-12-31", UUID()), runDay: nil, week: Self.monday))
        #expect(!R.opensInPlan(.strengthDay("2026-12-20", UUID()), runDay: nil, week: Self.monday))
        #expect(!R.opensInPlan(.day("2026-12-20"), runDay: nil, week: Self.monday))
        #expect(R.opensInPlan(.workout(1), runDay: Self.monday, week: Self.monday))
        #expect(!R.opensInPlan(.workout(1), runDay: nil, week: Self.monday))
        #expect(!R.opensInPlan(.strength, runDay: nil, week: Self.monday))
        #expect(!R.opensInPlan(.day("2026-12-31"), runDay: nil, week: nil))
    }
}
