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
                context: TrainerChatContextBuilder.context(plan: plan, history: app.trainer.history, today: app.trainer.currentDay),
                store: .trainer,
                autoQuestion: autoQuestion,
                accessory: { question, answer in AnyView(actions(question: question, answer: answer, plan: plan)) }
            )
        }
    }

    private func actions(question: String, answer: ChatMessage, plan: TrainerPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(TrainerChatActions.detect(question: question, answer: answer.text, plan: plan, today: app.trainer.currentDay), id: \.self) { action in
                switch action {
                case .swap(let value):
                    Button(TrainerChatActions.label(for: value)) {
                        dismiss()
                        onSwap(value)
                    }
                    .buttonStyle(.ds(.secondary))
                case .request(let value):
                    Button(TrainerChatConstants.requestLabel) {
                        dismiss()
                        onRequest(value)
                    }
                    .buttonStyle(.ds(.secondary))
                }
            }
        }
    }
}
