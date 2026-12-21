import Insights
import SwiftUI

struct TrainerPlanStrengthCard: View {
    @Environment(AppModel.self) private var app
    let onOpen: (TrainerPlanSheet) -> Void

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let plan = model.strengthPlan
        let ended = model.isStrengthPlanEnded
        let summary = TrainerPlanSummary.strength(plan: plan, ended: ended, sessions: model.strengthSessions)
        DSLaneGroup(title: T.strengthPlanGroup, first: true) {
            if plan != nil {
                DSLane(title: summary.title, value: summary.validity ?? "", color: BrandColors.dim, style: .text)
            } else {
                DSLane(title: T.noStrengthPlan, value: T.noPlan, color: BrandColors.dim, style: .text)
            }
            if let trainer = summary.trainer {
                DSLane(title: T.trainerRow, value: trainer, color: BrandColors.dim, style: .text)
            }
            if let mfit = summary.mfit {
                DSLane(title: T.mfitRow, value: mfit, color: BrandColors.dim, style: .text)
            }
        }
        if let support = summary.support {
            Text(support).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        if let plan, !ended {
            DSSectionTitle(T.builderRow).padding(.top, DSSpacing.s2)
            DSSegmentBar(
                options: TrainerPlanScreenConstants.builders.map { DSSegmentOption(value: $0, title: StrengthPlanText.builderName($0)) },
                selection: Binding(get: { plan.builder }, set: { builder in Task { await model.setStrengthBuilder(builder) } }),
                neutral: true
            )
        }
        TrainerClaudeStrengthPanel(showsActions: plan?.builder == .claude && !ended)
        DSLaneGroup(title: T.trainingsGroup) {
            NavigationLink(value: TrainerRoute.strength) { DSLane(title: T.strengthDetail, showsChevron: true) }
                .buttonStyle(.plain)
            Button { onOpen(.adjust(TrainerAdjustEntry(chip: .pain))) } label: {
                DSLane(title: TrainerStrengthText.painButton, value: T.painValue, color: BrandColors.dim, style: .text, showsChevron: true)
            }
            .buttonStyle(.plain)
        }
        Button(footerTitle(plan, ended: ended)) { onOpen(.strengthForm(formRequest(plan, ended: ended))) }
            .buttonStyle(.ds(.primary))
            .padding(.top, DSSpacing.s2)
    }

    private func formRequest(_ plan: StrengthPlan?, ended: Bool) -> StrengthPlanFormRequest {
        guard let plan else { return .new(.mobility) }
        return ended ? .new(plan.objective) : .edit
    }

    private func footerTitle(_ plan: StrengthPlan?, ended: Bool) -> String {
        guard plan != nil else { return T.newStrength }
        return ended ? StrengthPlanText.nextPlan : T.editStrength
    }
}
