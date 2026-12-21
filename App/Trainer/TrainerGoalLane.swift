import Insights
import SwiftUI

struct TrainerGoalLane: View {
    let plan: TrainerPlan

    private typealias T = TrainerPlanPageText

    var body: some View {
        NavigationLink(value: TrainerRoute.goal) {
            DSLaneGroup(first: true) {
                if let needed = TrainerEngine.requiredThreshold(target: plan.target) {
                    let gap = T.thresholdGap(current: plan.paces.threshold, needed: needed)
                    DSLane(
                        title: T.thresholdLine(current: plan.paces.threshold, needed: needed),
                        value: gap ?? T.thresholdOnTrack,
                        color: gap == nil ? BrandColors.accent : BrandColors.attentionText,
                        style: .strong, showsChevron: true
                    )
                } else {
                    DSLane(title: T.goalLane, showsChevron: true)
                }
            }
        }
        .buttonStyle(.cardLink)
    }
}
