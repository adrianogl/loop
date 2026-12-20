import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerPlanHeaderCard: View {
    let plan: TrainerPlan
    let cells: [TrainerWeekCell]
    let weeksToTarget: Int?
    let weekProgress: String?
    let onToggleLight: (Day) -> Void
    let onSelect: (Day) -> Void
    var cycle: TrainerCycleReview?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let cycle {
                TrainerPlanGoalRow(plan: plan, weeksToTarget: weeksToTarget, weekProgress: weekProgress)
                Divider()
                result(cycle)
            } else {
                TrainerGoalLink(plan: plan, weekProgress: weekProgress)
            }
            Divider()
            TrainerWeekStrip(cells: cells, onToggleLight: onToggleLight, onSelect: onSelect)
            if cycle != nil {
                NavigationLink(value: TrainerRoute.cycle) { CardLinkFooter(title: CardLinkConstants.cycle) }
                    .buttonStyle(.cardLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func result(_ review: TrainerCycleReview) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(TrainerCycleText.resultTitle)
                .font(.caption.weight(.medium))
                .tracking(1)
                .textCase(.uppercase)
                .foregroundStyle(BrandColors.dim)
            if let value = TrainerCycleText.resultValue(review, goalMeters: plan.target.distanceMeters) {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(value).font(BrandFonts.number(18)).foregroundStyle(BrandColors.text)
                    if let caption = TrainerCycleText.resultCaption(review, goalMeters: plan.target.distanceMeters) {
                        Text(caption).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                }
            }
            Text(TrainerCycleText.suggestionLine(review, dated: plan.target.date != nil))
                .font(.footnote)
                .foregroundStyle(TrainerCycleConstants.textColor(for: review.verdict))
        }
    }
}

struct TrainerPlanGoalRow: View {
    let plan: TrainerPlan
    var weeksToTarget: Int?
    var weekProgress: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                DSCardLabel(TrainerText.goalLabel)
                Spacer(minLength: 6)
                if let weekProgress {
                    Text(weekProgress).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            Text(TrainerText.targetTitle(plan.target)).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
            Text(TrainerText.goalCaption(plan: plan, weeks: weeksToTarget)).font(.caption).foregroundStyle(BrandColors.dim)
            if let needed = TrainerEngine.requiredThreshold(target: plan.target) {
                HStack(alignment: .top, spacing: 12) {
                    DSStat(value: WorkoutFormat.clock(plan.paces.threshold), label: TrainerText.thresholdNowLabel)
                    DSStat(value: "~" + WorkoutFormat.clock(needed), label: TrainerText.thresholdNeededLabel)
                }
                .padding(.top, 4)
                Text(TrainerText.thresholdGap(current: plan.paces.threshold, needed: needed))
                    .font(.footnote)
                    .foregroundStyle(plan.paces.threshold > needed ? BrandColors.attentionText : BrandColors.accent)
                if let entry = TrainerEngine.goalPaceThreshold(target: plan.target),
                   !TrainerEngine.goalPaceOpen(target: plan.target, paces: plan.paces) {
                    Text(TrainerText.goalPaceEntry(entry))
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                }
            }
        }
    }
}
