import Insights
import SwiftUI

struct BadgeWorkoutLink<Label: View>: View {
    let badge: PlanBadge
    @ViewBuilder var label: Label

    var body: some View {
        if let id = badge.earned?.activityId {
            NavigationLink(value: badge.kind == .strength ? EvolutionRoute.strengthWorkout(id) : .workout(id)) {
                label.contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
        } else {
            label
        }
    }
}
