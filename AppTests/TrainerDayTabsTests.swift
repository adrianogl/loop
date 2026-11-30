import Testing
import TrainingCore
@testable import trAIning

struct TrainerDayTabsTests {
    private func run(_ id: Int64, km: Double) -> TrainerDayRun {
        TrainerDayRun(activityId: id, meters: km * 1_000, label: "\(km) km")
    }

    @Test func plannedTapOpensPlannedWithDoneAvailable() {
        let state = TrainerDayTabs.state(hasPlan: true, runs: [run(1, km: 10)], plannedRunId: 1, requested: .planned, activityId: nil)
        #expect(state.tab == .planned)
        #expect(state.plannedEnabled)
        #expect(state.doneEnabled)
        #expect(state.activityId == 1)
        #expect(!state.showsRunPicker)
    }

    @Test func doneTapOpensTheSameDayInDone() {
        let state = TrainerDayTabs.state(hasPlan: true, runs: [run(1, km: 10)], plannedRunId: 1, requested: .done, activityId: 1)
        #expect(state.tab == .done)
        #expect(state.activityId == 1)
    }

    @Test func futureDayKeepsDoneDisabled() {
        let state = TrainerDayTabs.state(hasPlan: true, runs: [], plannedRunId: nil, requested: .done, activityId: nil)
        #expect(state.tab == .planned)
        #expect(state.plannedEnabled)
        #expect(!state.doneEnabled)
        #expect(state.activityId == nil)
    }

    @Test func runWithoutPlanOpensDoneWithPlannedDisabled() {
        let state = TrainerDayTabs.state(hasPlan: false, runs: [run(7, km: 5)], plannedRunId: nil, requested: .planned, activityId: nil)
        #expect(state.tab == .done)
        #expect(!state.plannedEnabled)
        #expect(state.doneEnabled)
        #expect(state.activityId == 7)
    }

    @Test func severalRunsDefaultToThePlannedOneAndShowThePicker() {
        let runs = [run(1, km: 3), run(2, km: 12)]
        let state = TrainerDayTabs.state(hasPlan: true, runs: runs, plannedRunId: 1, requested: .done, activityId: nil)
        #expect(state.activityId == 1)
        #expect(state.showsRunPicker)
    }

    @Test func severalRunsWithoutPlannedRunDefaultToTheLongest() {
        let runs = [run(1, km: 3), run(2, km: 12), run(3, km: 6)]
        let state = TrainerDayTabs.state(hasPlan: true, runs: runs, plannedRunId: nil, requested: .done, activityId: nil)
        #expect(state.activityId == 2)
    }

    @Test func chosenRunWinsOverTheDefault() {
        let runs = [run(1, km: 3), run(2, km: 12)]
        let state = TrainerDayTabs.state(hasPlan: true, runs: runs, plannedRunId: 2, requested: .done, activityId: 1)
        #expect(state.activityId == 1)
    }

    @Test func unknownRunFallsBackToTheDefault() {
        let state = TrainerDayTabs.state(hasPlan: true, runs: [run(1, km: 3), run(2, km: 12)], plannedRunId: nil, requested: .done, activityId: 99)
        #expect(state.activityId == 2)
    }

    @Test func workoutRouteOpensTheDayOnlyForRunsOnPlanDays() {
        #expect(TrainerDayTabs.opensDay(isRun: true, hasPlan: true))
        #expect(!TrainerDayTabs.opensDay(isRun: true, hasPlan: false))
        #expect(!TrainerDayTabs.opensDay(isRun: false, hasPlan: true))
    }

    @Test func runLabelUsesDistanceAndDuration() {
        let row = WorkoutRowData(
            activityId: 4, title: "Corrida", names: [], dayIso: "2026-11-29", dateText: "", distanceText: "10,2 km",
            durationText: "52:10", paceText: nil, hasPrescription: false, score: nil, kilometers: 10,
            zoneShares: [], weekStart: Day(iso: "2026-11-23") ?? Day.today()
        )
        let run = TrainerDayTabs.run(row)
        #expect(run.label == "10,2 km · 52:10")
        #expect(run.meters == 10_000)
    }
}
