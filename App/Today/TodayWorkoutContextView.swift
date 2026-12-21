import SwiftUI

struct TodayWorkoutContextView: View {
    let context: TodayWorkoutContext

    var body: some View {
        DSLane(title: TodayConstants.workoutContextReadiness, value: context.readiness, style: .strong)
    }
}
