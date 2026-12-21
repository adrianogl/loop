import SwiftUI

struct RemoteSyncSection: View {
    typealias C = RemoteSyncSettingsConstants
    let model: RemoteSyncModel
    var part = RemoteSyncPart.sync
    @State private var revealedWatchToken: String?
    @State private var confirmsRegenerate = false
    @State private var confirmsRevoke = false

    var body: some View {
        switch part {
        case .sync:
            accountSection
        case .watch:
            if model.isEnabled {
                watchSection
            } else {
                DSStatusLine(tone: .attention, text: C.watchNeedsSync)
                DSLaneGroup(title: C.tokenGroup) {
                    DSLane(title: C.stateRow) { DSStateBadge(tone: .neutral, text: C.noTokenBadge) }
                }
            }
        }
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: C.sectionTitle) {
                DSLane(title: C.stateRow, detail: statusDetail) { DSStateBadge(tone: statusTone, text: C.badge(statusTitle)) }
                if model.status == .failed(.quotaExceeded) {
                    DSStatusLine(tone: nil, text: C.quotaHint).padding(.bottom, DSSpacing.s2)
                }
                if model.tooLarge > 0 {
                    DSStatusLine(tone: .attention, text: C.tooLarge(model.tooLarge)).padding(.bottom, DSSpacing.s2)
                }
                DSLaneAction(title: C.syncNow) { Task { await model.syncNow() } }
                    .disabled(model.status == .syncing)
            }
            Text(C.accountNote).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }

    @ViewBuilder
    private var watchSection: some View {
        DSLaneGroup(title: C.tokenGroup, first: true) {
            DSLane(title: C.stateRow) {
                DSStateBadge(tone: model.hasWatchToken ? .good : .neutral, text: model.hasWatchToken ? C.activeBadge : C.noTokenBadge)
            }
            if model.hasWatchToken {
                if let revealedWatchToken {
                    DSLane(title: revealedWatchToken) {
                        Button(C.watchHide) { self.revealedWatchToken = nil }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent).buttonStyle(.plain)
                            .frame(minHeight: DSLaneConstants.minHeight)
                    }
                    .textSelection(.enabled)
                } else {
                    DSLane(title: C.maskedToken, detail: C.showKeyDetail) {
                        Button(C.watchShowShort) { Task { revealedWatchToken = await model.revealWatchToken() } }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent).buttonStyle(.plain)
                            .frame(minHeight: DSLaneConstants.minHeight)
                    }
                }
            }
        }
        if model.hasWatchToken {
            Button(C.watchCopy) { Task { await model.copyWatchToken() } }
                .buttonStyle(.ds(.primary))
        } else {
            Text(C.watchOffDescription).font(.footnote).foregroundStyle(BrandColors.dim)
            Button(model.isWorking ? C.watchGenerating : C.watchGenerate) { Task { await model.generateWatchToken() } }
                .buttonStyle(.ds(.primary))
                .disabled(model.isWorking)
        }
        if let message = model.watchMessage {
            DSStatusLine(tone: nil, text: message)
        }
        if let error = model.watchError {
            DSStatusLine(tone: .bad, text: error)
        }
        if model.hasWatchToken {
            DSLaneGroup(title: C.howToGroup) {
                ForEach(Array(C.watchSteps.enumerated()), id: \.offset) { index, step in
                    DSLane(title: C.step(index + 1, step))
                }
            }
        }
        Text(C.watchNote).font(.footnote).foregroundStyle(BrandColors.dim)
            .toolbar {
                if model.hasWatchToken {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button(C.watchRegenerate) { confirmsRegenerate = true }
                            Button(C.watchRevoke, role: .destructive) { confirmsRevoke = true }
                        } label: {
                            Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                        }
                        .disabled(model.isWorking)
                    }
                }
            }
            .confirmationDialog(C.watchRegenerateTitle, isPresented: $confirmsRegenerate, titleVisibility: .visible) {
                Button(C.watchRegenerate, role: .destructive) {
                    revealedWatchToken = nil
                    Task { await model.generateWatchToken() }
                }
                Button(C.cancel, role: .cancel) {}
            } message: {
                Text(C.watchRegenerateMessage)
            }
            .confirmationDialog(C.watchRevokeTitle, isPresented: $confirmsRevoke, titleVisibility: .visible) {
                Button(C.watchRevoke, role: .destructive) {
                    revealedWatchToken = nil
                    Task { await model.revokeWatchToken() }
                }
                Button(C.cancel, role: .cancel) {}
            } message: {
                Text(C.watchRevokeMessage)
            }
    }

    private var statusTitle: String {
        switch model.status {
        case .off, .idle: C.synced
        case .syncing: C.syncing
        case .waitingForNetwork(let pending): C.waiting(pending)
        case .failed(let problem): C.problem(problem)
        }
    }

    private var statusDetail: String? {
        guard model.status == .idle else { return nil }
        guard let lastSync = model.lastSync else { return C.neverSynced }
        return C.relative(lastSync)
    }

    private var statusTone: DSStateTone {
        switch model.status {
        case .off, .idle: .good
        case .syncing: .neutral
        case .waitingForNetwork: .attention
        case .failed: .bad
        }
    }
}
