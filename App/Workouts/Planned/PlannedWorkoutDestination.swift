import GarminAPI
import SwiftUI

struct PlannedWorkoutDestination: View {
    @Environment(AppModel.self) private var app
    let plan: PlannedWorkout
    let week: [PlannedWorkout]

    var body: some View {
        if let row = app.trainer.loopRow(for: plan) {
            TrainerDayScreen(iso: row.id)
        } else {
            PlannedWorkoutDetailView(plan: plan, week: week)
        }
    }
}
