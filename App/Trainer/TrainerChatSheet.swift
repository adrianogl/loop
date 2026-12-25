import Insights
import SwiftUI

struct TrainerChatSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var autoQuestion: String?
    let onSwap: (TrainerChatSwap) -> Void
    let onRequest: (TrainerRequestPrefill) -> Void

    var body: some View {
        if let plan = app.trainer.plan {
            WorkoutChatSheet(
                activityId: TrainerChatConstants.key,
                context: TrainerChatContextBuilder.context(plan: app.trainer.shownPlan ?? plan, history: app.trainer.history, today: app.trainer.currentDay, pauses: app.trainer.mfitPauses, isVisible: app.trainer.isVisible),
                store: .trainer,
                autoQuestion: autoQuestion,
                accessory: { question, answer in AnyView(actions(question: question, answer: answer, plan: plan)) },
                style: .plain
            )
        }
    }

    private func actions(question: String, answer: ChatMessage, plan: TrainerPlan) -> some View {
        let detected = TrainerChatActions.detect(question: question, answer: answer.text, plan: plan, today: app.trainer.currentDay, isVisible: app.trainer.isVisible)
        let swaps = detected.compactMap { action -> TrainerChatSwap? in
            if case .swap(let value) = action { return value }
            return nil
        }
        let request = detected.compactMap { action -> TrainerRequestPrefill? in
            if case .request(let value) = action { return value }
            return nil
        }.first
        let rows = swaps.first.flatMap { app.trainer.swapProposal($0)?.rows } ?? []
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if !rows.isEmpty {
                DSLaneGroup {
                    ForEach(rows) { row in
                        TrainerAdjustChangeLine(row: row)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, DSLaneConstants.verticalPadding)
                            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    }
                }
            }
            if let request {
                Button(TrainerChatConstants.requestLabel) {
                    dismiss()
                    onRequest(request)
                }
                .buttonStyle(.ds(.primary))
            }
            ForEach(swaps, id: \.self) { value in
                Button(TrainerChatActions.label(for: value)) {
                    dismiss()
                    onSwap(value)
                }
                .buttonStyle(.ds(request == nil ? .primary : .text))
            }
        }
    }
}
