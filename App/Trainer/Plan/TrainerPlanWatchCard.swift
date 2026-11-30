import MFIT
import SwiftUI
import TrainingCore

struct TrainerPlanWatchCard: View {
    @Environment(AppModel.self) private var app
    let onOpen: (TrainerPlanSheet) -> Void
    @State private var settings = TrainerSendStore().settings()
    @State private var revision = 0

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let isApple = app.watchKind == .appleWatch
        let summary = watchSummary(isApple: isApple)
        VStack(alignment: .leading, spacing: 0) {
            TrainerPlanCardHeader(label: T.watchLabel, info: summary.device, title: summary.title, support: summary.support)
                .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
            if !isApple {
                let toggles = TrainerPlanSummary.toggles(settings)
                TrainerPlanRow(title: T.runToggle) {
                    Toggle(T.runToggle, isOn: Binding(get: { toggles.run }, set: { apply(run: $0) }))
                        .labelsHidden().tint(BrandColors.accentFill)
                }
                TrainerPlanRow(title: T.strengthToggle) {
                    Toggle(T.strengthToggle, isOn: Binding(get: { toggles.strength }, set: { apply(strength: $0) }))
                        .labelsHidden().tint(BrandColors.accentFill)
                }
            }
            Text(app.garminAccount.client == nil && !isApple ? TrainerSendText.needsLogin : summary.note)
                .font(.caption).foregroundStyle(BrandColors.dim)
                .padding(.top, TrainerPlanScreenConstants.rowsTop)
            Button { onOpen(.send) } label: { CardLinkFooter(title: T.sendDetail) }
                .buttonStyle(.cardLink)
                .padding(.top, TrainerPlanScreenConstants.rowsTop)
        }
        .id(revision)
        .brandCard()
        .onChange(of: model.isSendingToGarmin) {
            settings = TrainerSendStore().settings()
            revision += 1
        }
    }

    private func watchSummary(isApple: Bool) -> TrainerPlanWatchSummary {
        let store = TrainerSendStore()
        let program = settings.sendsMFIT ? StrengthProgramStore().load().program : nil
        let last = TrainerPlanSummary.lastSendDay(
            planLast: model.sendLastDay, mfitEnd: program.map { MFITSendBuilder.end($0, today: model.currentDay) }
        )
        return TrainerPlanSummary.watch(
            records: store.records(), updatedAt: store.ledger().updatedAt, first: model.currentDay, last: last, isApple: isApple,
            runFromTrainer: settings.runFromTrainer, sending: model.isSendingToGarmin, now: .now
        )
    }

    private func apply(run: Bool? = nil, strength: Bool? = nil) {
        let store = TrainerSendStore()
        let updated = TrainerPlanSummary.settings(store.settings(), run: run, strength: strength)
        store.save(updated)
        settings = updated
        let client = app.garminAccount.client
        Task {
            await model.checkWatchPending()
            await model.autoSend(client: client)
        }
    }
}
