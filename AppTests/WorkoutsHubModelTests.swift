import Testing
@testable import trAIning

@Suite struct WorkoutsHubModelTests {
    @Test func planShowsTheWeek() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.week.rawValue, hasPlan: true, hasTrainerRoute: false) == .week)
    }

    @Test func withoutPlanFallsBackToDoneList() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.week.rawValue, hasPlan: false, hasTrainerRoute: false) == .done)
    }

    @Test func calendarModeShowsTheMonthWithOrWithoutPlan() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: true, hasTrainerRoute: false) == .month)
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: false, hasTrainerRoute: false) == .month)
    }

    @Test func savedListModeMigratesToTheWeek() {
        #expect(WorkoutsHubModel.screen(modeRaw: "list", hasPlan: true, hasTrainerRoute: false) == .week)
        #expect(WorkoutsHubModel.screen(modeRaw: "list", hasPlan: false, hasTrainerRoute: false) == .done)
        #expect(WorkoutsHubModel.screen(modeRaw: "", hasPlan: true, hasTrainerRoute: false) == .week)
    }

    @Test func pushedTrainerRouteAlwaysShowsTheWeek() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: true, hasTrainerRoute: true) == .week)
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.week.rawValue, hasPlan: false, hasTrainerRoute: true) == .week)
    }

    @Test func calendarButtonTogglesBetweenWeekAndMonth() {
        #expect(WorkoutsHubModel.toggledMode(from: .week) == .calendar)
        #expect(WorkoutsHubModel.toggledMode(from: .done) == .calendar)
        #expect(WorkoutsHubModel.toggledMode(from: .month) == .week)
    }
}
