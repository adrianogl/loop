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
        VStack(alignment: .leading, spacing: 0) {
            TrainerPlanCardHeader(label: T.strengthLabel, info: summary.validity, title: summary.title, support: summary.support)
                .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
            if let trainer = summary.trainer {
                TrainerPlanRow(title: T.trainerRow, value: trainer)
            }
            if let mfit = summary.mfit {
                TrainerPlanRow(title: T.mfitRow, value: mfit, brand: .mfit)
            }
            if let plan, !ended {
                TrainerPlanRow(title: T.builderRow) {
                    Picker(T.builderRow, selection: Binding(get: { plan.builder }, set: { builder in
                        Task { await model.setStrengthBuilder(builder) }
                    })) {
                        ForEach(TrainerPlanScreenConstants.builders, id: \.self) { Text(StrengthPlanText.builderName($0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
            TrainerClaudeStrengthPanel(showsActions: plan?.builder == .claude && !ended)
                .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
            NavigationLink(value: TrainerRoute.strength) { TrainerPlanRow(title: T.strengthDetail, value: nil, showsChevron: true) }
                .buttonStyle(.plain)
            Button { onOpen(.adjust(TrainerAdjustEntry(chip: .pain))) } label: { TrainerPlanRow(title: TrainerStrengthText.painButton, value: nil, showsChevron: true) }
                .buttonStyle(.plain)
            Button { onOpen(.strengthForm(formRequest(plan, ended: ended))) } label: { CardLinkFooter(title: footerTitle(plan, ended: ended)) }
                .buttonStyle(.cardLink)
                .padding(.top, TrainerPlanScreenConstants.cardSpacing)
        }
        .brandCard()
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
