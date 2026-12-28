import LoopCore
import SwiftUI

struct TrainerStrengthDestination: View {
    let iso: String
    let sessionId: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.isInWeekSplit) private var isInWeekSplit
    @State private var actions: TrainerHeaderActions?

    var body: some View {
        VStack(spacing: 0) {
            if isInWeekSplit { TrainerPaneDate(text: Day(iso: iso).map(TrainerText.longDate) ?? "") { actions?.view } }
            page
        }
        .background(BrandBackground())
        .onPreferenceChange(TrainerHeaderActionsKey.self) { actions = $0 }
    }

    @ViewBuilder
    private var page: some View {
        if app.trainer.storedMFITSessions.contains(where: { $0.id == sessionId }) {
            if let workout = TrainerMFITStrength.workout(sessionId, in: StrengthProgramStore().load()) {
                StrengthPlannedDetailView(workoutId: workout.id, dayIso: iso)
            } else {
                ScrollView {
                    DSAnswerHeadline(primary: WorkoutDetailConstants.notFoundTitle + ".", secondary: WorkoutDetailConstants.notFoundText, level: .subpage)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(BrandConstants.screenPadding)
                }
            }
        } else {
            TrainerStrengthWorkoutView(iso: iso, sessionId: sessionId)
        }
    }
}
