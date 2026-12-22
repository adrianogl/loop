import Testing
@testable import loop

@Suite struct WorkoutsHubModelTests {
    @Test func planShowsTheWeek() {
        #expect(WorkoutsHubModel.screen(modeRaw: "", hasPlan: true, hasTrainerRoute: false) == .week)
    }

    @Test func withoutPlanOpensTheMonth() {
        #expect(WorkoutsHubModel.screen(modeRaw: "", hasPlan: false, hasTrainerRoute: false) == .month)
    }

    @Test func chosenWeekStaysEvenWithoutPlan() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.week.rawValue, hasPlan: false, hasTrainerRoute: false) == .week)
    }

    @Test func calendarModeShowsTheMonthWithOrWithoutPlan() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: true, hasTrainerRoute: false) == .month)
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: false, hasTrainerRoute: false) == .month)
    }

    @Test func savedListModeFallsBackByPlan() {
        #expect(WorkoutsHubModel.screen(modeRaw: "list", hasPlan: true, hasTrainerRoute: false) == .week)
        #expect(WorkoutsHubModel.screen(modeRaw: "done", hasPlan: true, hasTrainerRoute: false) == .week)
        #expect(WorkoutsHubModel.screen(modeRaw: "done", hasPlan: false, hasTrainerRoute: false) == .month)
        #expect(WorkoutsHubModel.screen(modeRaw: "list", hasPlan: false, hasTrainerRoute: false) == .month)
    }

    @Test func pushedTrainerRouteAlwaysShowsTheWeek() {
        #expect(WorkoutsHubModel.screen(modeRaw: WorkoutListMode.calendar.rawValue, hasPlan: true, hasTrainerRoute: true) == .week)
        #expect(WorkoutsHubModel.screen(modeRaw: "done", hasPlan: false, hasTrainerRoute: true) == .week)
    }

    @Test func eachScreenSavesItsMode() {
        #expect(WorkoutsHubModel.mode(for: .week) == .week)
        #expect(WorkoutsHubModel.mode(for: .month) == .calendar)
    }
}
