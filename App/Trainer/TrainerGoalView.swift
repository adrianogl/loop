import Insights
import SwiftUI
import LoopCore

struct TrainerGoalLink: View {
    let plan: TrainerPlan
    let weekProgress: String?

    var body: some View {
        NavigationLink(value: TrainerRoute.goal) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(TrainerText.targetTitle(plan.target)).font(.headline).foregroundStyle(BrandColors.text)
                        Spacer(minLength: 6)
                        if let weekProgress {
                            Text(weekProgress).font(.caption).foregroundStyle(BrandColors.dim)
                        }
                    }
                    if let needed = TrainerEngine.requiredThreshold(target: plan.target) {
                        let behind = plan.paces.threshold > needed
                        Text(TrainerUpNextText.goalLine(current: plan.paces.threshold, needed: needed, behind: behind))
                            .font(.footnote)
                            .foregroundStyle(behind ? BrandColors.attentionText : BrandColors.ready)
                    }
                }
                CardLinkChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct TrainerGoalView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let model = app.trainer
        ScrollView {
            if let plan = model.plan {
                TrainerPlanGoalRow(plan: plan, weeksToTarget: model.weeksToTarget,
                                   weekProgress: TrainerText.weekProgress(index: model.currentWeekIndex, total: plan.weeks.count))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .brandCard()
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }
        }
        .background(BrandBackground())
        .navigationTitle(TrainerUpNextConstants.goalTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
