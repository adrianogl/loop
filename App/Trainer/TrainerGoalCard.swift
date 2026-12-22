import Insights
import SwiftUI

struct TrainerGoalCard: View {
    let plan: TrainerPlan
    var weeksToTarget: Int?

    private typealias T = TrainerPlanPageText

    var body: some View {
        NavigationLink(value: TrainerRoute.goal) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(T.goalCaption(weeksLeft: weeksToTarget)).font(.footnote).foregroundStyle(BrandColors.dim)
                Text(TrainerText.targetTitle(plan.target)).font(.headline).foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                threshold
            }
            .brandCard()
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.cardLink)
    }

    private var threshold: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            if let needed = TrainerEngine.requiredThreshold(target: plan.target) {
                let gap = T.thresholdGap(current: plan.paces.threshold, needed: needed)
                Text(T.thresholdLine(current: plan.paces.threshold, needed: needed)).font(.subheadline).foregroundStyle(BrandColors.dim)
                Spacer(minLength: 0)
                Text(gap ?? T.thresholdOnTrack).font(.subheadline.weight(.semibold))
                    .foregroundStyle(gap == nil ? BrandColors.accent : BrandColors.attentionText)
            } else {
                Text(T.goalLane).font(.subheadline).foregroundStyle(BrandColors.dim)
                Spacer(minLength: 0)
            }
            CardLinkChevron()
        }
    }
}
