import SwiftUI

struct StrengthActivityDetailView: View {
    @Environment(AppModel.self) private var app
    let activityId: Int64
    @State private var model = StrengthModel()
    @State private var sets = StrengthSetsModel()
    @State private var confirmsDelete = false

    var body: some View {
        StrengthSessionView(model: model, sets: sets, sessionId: activityId)
            .task(id: activityId) {
                let live = StrengthLiveModel.shared.snapshot
                sets.showStored(activityId: activityId, live: live)
                await model.load(container: app.container, client: app.mfitAccount.client, plan: app.trainer.plan)
                let workout = model.session(id: activityId)?.workoutId.flatMap(model.workout)
                await sets.load(activityId: activityId, workout: workout, live: live, client: app.garminAccount.client)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ActivityDeleteButton(isPresented: $confirmsDelete)
                    } label: {
                        Image(systemName: WorkoutDetailConstants.actionsSymbol)
                    }
                    .accessibilityLabel(WorkoutDetailConstants.actionsTitle)
                }
            }
            .activityDeletion(activityId, isPresented: $confirmsDelete)
    }
}
