import SwiftUI

struct WorkoutsHubView: View {
    @Binding var trainerPath: [TrainerRoute]
    @Environment(AppModel.self) private var app
    @AppStorage(WorkoutCalendarConstants.modeKey) private var modeRaw = WorkoutListMode.week.rawValue

    private var screen: WorkoutsScreen {
        WorkoutsHubModel.screen(modeRaw: modeRaw, hasPlan: app.trainer.plan != nil, hasTrainerRoute: !trainerPath.isEmpty)
    }

    var body: some View {
        if screen == .week {
            NavigationStack(path: $trainerPath) {
                TrainerView(part: .week, header: AnyView(WorkoutsHeader(showsMonth: false, onToggleMonth: toggleMonth, onPlan: openPlan)))
            }
        } else {
            WorkoutListView(showsCalendar: screen == .month, onToggleCalendar: toggleMonth, onPlan: openPlan)
        }
    }

    private func toggleMonth() {
        modeRaw = WorkoutsHubModel.toggledMode(from: screen).rawValue
    }

    private func openPlan() {
        modeRaw = WorkoutListMode.week.rawValue
        trainerPath = [.plan]
    }
}
