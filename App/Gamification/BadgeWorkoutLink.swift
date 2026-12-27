import Insights
import SwiftUI

struct BadgeWorkoutLink<Label: View>: View {
    let badge: PlanBadge
    @ViewBuilder var label: Label

    var body: some View {
        if let id = badge.earned?.activityId {
            NavigationLink(value: [.strength, .strengthCount].contains(badge.kind) ? EvolutionRoute.strengthWorkout(id) : .workout(id)) {
                label.contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
        } else {
            label
        }
    }
}
