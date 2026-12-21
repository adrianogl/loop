import SwiftUI

struct WorkoutsHubView: View {
    @Binding var trainerPath: [TrainerRoute]
    @Environment(AppModel.self) private var app
    @AppStorage(WorkoutCalendarConstants.modeKey) private var modeRaw = ""

    private var screen: WorkoutsScreen {
        WorkoutsHubModel.screen(modeRaw: modeRaw, hasPlan: app.trainer.plan != nil, hasTrainerRoute: !trainerPath.isEmpty)
    }

    var body: some View {
        let bar = PlanTopBar(screen: screen, onSelect: select, onRoute: { trainerPath.append($0) })
        if screen == .week {
            NavigationStack(path: $trainerPath) {
                TrainerView(header: AnyView(bar))
            }
            .rootCornersClearance(!trainerPath.isEmpty)
        } else {
            WorkoutListView(showsCalendar: screen == .month, header: AnyView(bar))
        }
    }

    private func select(_ screen: WorkoutsScreen) {
        modeRaw = WorkoutsHubModel.mode(for: screen).rawValue
    }
}
