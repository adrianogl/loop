import Insights
import SwiftUI
import LoopCore

struct TrainerPlanWatchLanes: View {
    @Environment(AppModel.self) private var app
    let onOpen: (TrainerPlanSheet) -> Void
    @State private var settings = TrainerSendStore().settings()
    @State private var revision = 0

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let isApple = app.watchKind == .appleWatch
        let summary = watchSummary(isApple: isApple)
        DSLaneGroup(title: isApple ? T.appleSendGroup : T.publishSection) {
            ForEach(TrainerPlanSummary.watchRows(summary), id: \.self) { row in
                DSLane(title: row.title, detail: row.detail, value: row.value, color: BrandColors.dim, style: .text)
            }
            let toggles = TrainerPlanSummary.toggles(settings)
            if TrainerPlanSummary.showsSendToggles(isApple: isApple) {
                DSLaneToggle(title: T.runToggle, isOn: Binding(get: { toggles.run }, set: { apply(run: $0) }))
                DSLaneToggle(title: T.strengthToggle, isOn: Binding(get: { toggles.strength }, set: { apply(strength: $0) }))
            }
        }
        .id(revision)
        .onChange(of: model.isSendingToGarmin) {
            settings = TrainerSendStore().settings()
            revision += 1
        }
        Text(app.garminAccount.client == nil && !isApple ? TrainerSendText.needsLogin : summary.note)
            .font(.footnote).foregroundStyle(BrandColors.dim)
        Button(T.sendDetail) { onOpen(.send) }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.accent)
            .buttonStyle(.plain)
            .frame(minHeight: DSLaneConstants.minHeight)
    }

    private func watchSummary(isApple: Bool) -> TrainerPlanWatchSummary {
        let start = model.sendWeekStart
        return TrainerPlanSummary.watch(
            records: TrainerSendStore().records(), weekStart: start, weekIndex: model.weekNumber(of: start), isApple: isApple,
            sending: model.isSendingToGarmin, lastRun: model.publishLastRun(closed: start), publishMinutes: WeeklyPublishStore(defaults: model.defaults).publishMinutes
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
