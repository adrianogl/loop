import GarminAPI
import Insights
import SwiftUI
import LoopCore
import UIKit

struct TrainerClaudeStrengthPanel: View {
    @Environment(AppModel.self) private var app
    var showsActions = true
    var layout: TrainerClaudeStrengthLayout = .plan
    var onEditPlan: (() -> Void)?
    var onPendingChange: (Bool) -> Void = { _ in }
    @State private var showsRequest = false
    @State private var claudeImport: ClaudeImportState?
    @State private var inbox: ClaudeInbox?
    @State private var inboxPreview: ClaudeImportState?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        VStack(alignment: .leading, spacing: TrainerStrengthConstants.rowSpacing) {
            if let inbox, let preview = inboxPreview, Self.hasValid(preview) {
                inboxCard(inbox, preview: preview)
            }
            if showsActions, layout == .plan {
                Button(ClaudeText.askButton) { showsRequest = true }
                    .buttonStyle(.ds(.secondary))
                Button(ClaudeText.pasteButton) { pasteFromClaude() }
                    .buttonStyle(.ds(.secondary))
            }
        }
        .toolbar {
            if layout == .page, showsActions || onEditPlan != nil || archivedPreview != nil {
                ToolbarItem(placement: .topBarTrailing) { menu }
            }
        }
        .dsModal(isPresented: $showsRequest) { ClaudeRequestSheet(race: model.claudeRaceTarget) }
        .dsModal(item: $claudeImport) { state in
            ClaudeImportSheet(summary: state.summary, results: state.results, failure: state.failure, planNotice: model.planNotice(for: state)) {
                model.applyClaudeImport(state)
                unscheduleReplacedMFIT(state.results)
                if let inbox, state.id == inboxPreview?.id {
                    discard(inbox)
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
        onPendingChange(inboxPreview.map(Self.hasValid) ?? false)
    }

    static func hasValid(_ preview: ClaudeImportState) -> Bool {
        preview.results.contains(where: \.isValid)
    }

    private var archivedPreview: ClaudeImportState? {
        guard let preview = inboxPreview, !Self.hasValid(preview) else { return nil }
        return preview
    }

    private var menu: some View {
        Menu {
            if showsActions {
                Button(ClaudeText.askButton) { showsRequest = true }
                Button(ClaudeText.pasteButton) { pasteFromClaude() }
            }
            if let onEditPlan {
                Button(StrengthPlanText.editPlan, action: onEditPlan)
            }
            if let inbox, let preview = archivedPreview {
                Divider()
                Button(TrainerStrengthText.claudeArchivedReview) { claudeImport = preview }
                Button(TrainerStrengthText.claudeArchivedDiscard, role: .destructive) { discard(inbox) }
            }
        } label: {
            Image(systemName: TrainerStrengthConstants.menuSymbol)
        }
        .accessibilityLabel(TrainerStrengthText.menuLabel)
    }

    private func discard(_ inbox: ClaudeInbox) {
        ClaudeMailbox().markSeen(inbox)
        self.inbox = nil
        inboxPreview = nil
        onPendingChange(false)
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
        return TrainerStrengthPendingCard(
            title: ClaudeText.inboxTitle,
            summary: preview.summary.map { "\"\($0)\"" },
            detail: ClaudeText.inboxCount(total: preview.results.count, valid: valid) + TrainerStrengthText.detailSeparator
                + inbox.savedAt.formatted(.relative(presentation: .named)),
            primary: ClaudeText.review,
            onPrimary: { claudeImport = preview },
            secondary: ClaudeText.discard,
            onSecondary: { discard(inbox) }
        ) {
            BrandLogoView(service: .claude, size: ClaudeConstants.logoSize)
        }
    }
}
