import GarminAPI
import Insights
import SwiftUI
import TrainingCore
import UIKit

struct TrainerClaudeStrengthPanel: View {
    @Environment(AppModel.self) private var app
    var showsActions = true
    @State private var showsRequest = false
    @State private var claudeImport: ClaudeImportState?
    @State private var inbox: ClaudeInbox?
    @State private var inboxPreview: ClaudeImportState?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        VStack(alignment: .leading, spacing: TrainerStrengthConstants.rowSpacing) {
            if let inbox, let preview = inboxPreview {
                inboxCard(inbox, preview: preview)
            }
            if showsActions {
                Button(ClaudeText.askButton) { showsRequest = true }
                    .buttonStyle(.ds(.secondary))
                Button(ClaudeText.pasteButton) { pasteFromClaude() }
                    .buttonStyle(.ds(.secondary))
            }
        }
        .sheet(isPresented: $showsRequest) { ClaudeRequestSheet(race: model.claudeRaceTarget) }
        .sheet(item: $claudeImport) { state in
            ClaudeImportSheet(summary: state.summary, results: state.results, failure: state.failure, planNotice: model.planNotice(for: state)) {
                model.applyClaudeImport(state)
                unscheduleReplacedMFIT(state.results)
                if let inbox, state.id == inboxPreview?.id {
                    ClaudeMailbox().markSeen(inbox)
                    self.inbox = nil
                }
            }
        }
        .task(id: app.remoteSync.lastSync) { refresh() }
        .onChange(of: model.strengthSessions) { refresh() }
    }

    private func refresh() {
        let race = model.claudeRaceTarget
        if model.publishClaudeContext(race: race) {
            app.remoteSync.scheduleSync()
        }
        inbox = ClaudeMailbox().unseen()
        inboxPreview = inbox.map { model.claudeInboxResults($0, race: race) }
    }

    private func pasteFromClaude() {
        claudeImport = model.claudeImportState(parsing: UIPasteboard.general.string ?? "", race: model.claudeRaceTarget)
    }

    private func unscheduleReplacedMFIT(_ results: [ClaudeDayResult]) {
        let days = results.filter { $0.isValid && $0.replacesMFIT }.compactMap(\.day)
        guard !days.isEmpty, let client = app.garminAccount.client else { return }
        let created = Set(TrainerSendStore().records().values.map(\.workoutId))
        Task {
            for day in days {
                _ = try? await GarminPlannedUpload.unscheduleStrength(client: client, on: day, keeping: created)
            }
        }
    }

    private func inboxCard(_ inbox: ClaudeInbox, preview: ClaudeImportState) -> some View {
        let valid = preview.results.filter(\.isValid).count
        let shape = RoundedRectangle(cornerRadius: TrainerStrengthConstants.bannerCorner, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label {
                    Text(ClaudeText.inboxTitle).font(.subheadline.weight(.bold)).foregroundStyle(ClaudeConstants.color)
                } icon: {
                    BrandLogoView(service: .claude, size: ClaudeConstants.logoSize)
                }
                Spacer()
                Text(inbox.savedAt.formatted(.relative(presentation: .named))).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if let summary = preview.summary {
                Text("\"\(summary)\"").font(.footnote).foregroundStyle(BrandColors.text)
            }
            Text(ClaudeText.inboxCount(total: preview.results.count, valid: valid))
                .font(.caption).foregroundStyle(BrandColors.dim)
            Button(ClaudeText.review) { claudeImport = preview }
                .buttonStyle(.ds(.primary))
            Button(ClaudeText.discard) {
                ClaudeMailbox().markSeen(inbox)
                self.inbox = nil
            }
            .buttonStyle(.ds(.secondary))
        }
        .padding(TrainerStrengthConstants.bannerPadding)
        .background(ClaudeConstants.color.opacity(TrainerStrengthConstants.bannerTint), in: shape)
        .overlay(shape.strokeBorder(ClaudeConstants.color, lineWidth: TrainerStrengthConstants.bannerBorder))
    }
}
