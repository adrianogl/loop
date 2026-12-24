import Insights
import LoopCore
import SwiftUI

struct TrainerPlanReviewView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dsCloseModal) private var closeModal
    let review: TrainerPlanReview

    private typealias T = TrainerPlanReviewText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s6) {
                TrainerPlanReviewContent(plan: review.plan, today: review.today)
                decision
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(T.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var decision: some View {
        TrainerPlanDecision(
            start: review.draft.start, today: review.today, active: model.runningPlan, activeWeek: model.visibleWeek?.number, isWorking: model.isWorking,
            onConfirm: {
                Task {
                    await model.confirm(review.draft)
                    closeModal()
                }
            },
            onBack: { model.runningPlan == nil ? dismiss() : closeModal() }
        )
    }
}

struct TrainerPlanDecision: View {
    let start: Day
    let today: Day
    let active: TrainerPlan?
    let activeWeek: Int?
    let isWorking: Bool
    let onConfirm: () -> Void
    let onBack: () -> Void

    private typealias T = TrainerPlanReviewText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if let active {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    DSSectionTitle(T.activeTitle)
                    Text(T.activePlan(active, week: activeWeek)).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            DSLaneGroup {
                DSLane(title: active == nil ? T.planStarts : T.newPlanStarts, value: T.startLabel(start, today: today), style: .strong)
                if active != nil {
                    DSLane(title: T.currentPlan, value: start == today ? T.stopsToday : T.runs(until: start), style: .text)
                    DSLane(title: T.afterwards, value: T.toPrevious, style: .text)
                    DSLane(title: T.runsAndStrength, value: T.staySame, style: .text)
                } else if start > today {
                    DSLane(title: T.until, value: T.nothingUntil, style: .text)
                }
            }
            Button(action: onConfirm) {
                HStack(spacing: DSSpacing.s2) {
                    if isWorking { BrandLoader(size: .mini) }
                    Text(active == nil ? T.create : start == today ? T.replaceToday : T.replace(on: start))
                }
            }
            .buttonStyle(.ds(.primary))
            .disabled(isWorking)
            Button(active == nil ? T.goBack : T.keepCurrent, action: onBack)
                .buttonStyle(.ds(.text))
                .frame(maxWidth: .infinity)
        }
    }
}
