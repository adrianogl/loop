import SwiftUI

struct NoticeInboxView: View {
    private typealias C = NoticeInboxViewConstants

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var app: AppModel?
    let inbox: NoticeInboxModel
    var live = NoticeLiveItems()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ZStack {
                    Text(NoticeInboxText.title)
                        .font(.headline)
                        .foregroundStyle(BrandColors.text)
                        .accessibilityAddTraits(.isHeader)
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: C.closeSymbol).font(.subheadline.weight(.bold))
                                .foregroundStyle(BrandColors.text)
                                .frame(width: C.bellTapSize, height: C.bellTapSize)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(NoticeInboxText.close)
                        Spacer(minLength: DSSpacing.s2)
                        if inbox.unreadCount + live.unreadCount > 0 {
                            Button(NoticeInboxText.markAllRead) { markAllRead() }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BrandColors.accent)
                                .buttonStyle(.plain)
                                .frame(minHeight: C.bellTapSize)
                        }
                    }
                }
                .padding(.top, DSSpacing.s3)
                if inbox.entries.isEmpty, live.decisions.isEmpty, live.news.isEmpty {
                    Text(NoticeInboxText.empty).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                section(NoticeInboxText.decisions, entries: live.decisions + inbox.decisions, highlightsPlan: false)
                section(NoticeInboxText.updates, entries: live.news + inbox.updates, highlightsPlan: true)
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .presentationDragIndicator(.visible)
    }

    private func markAllRead() {
        inbox.markAllRead()
        for entry in live.decisions + live.news where !entry.isRead {
            switch entry.id {
            case C.liveUpdateId: app?.appUpdate.dismiss()
            case C.liveInstalledId: app?.installNotice.dismiss()
            case C.liveLoopId: app?.loopNotice.dismiss()
            default: break
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, entries: [NoticeEntry], highlightsPlan: Bool) -> some View {
        if !entries.isEmpty {
            let plans = highlightsPlan ? entries.filter { $0.link == C.planLink && !$0.isRead } : []
            let rows = entries.filter { !plans.contains($0) }
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSSectionTitle(title + C.titleSeparator + "\(entries.count)").padding(.top, DSSpacing.s2)
                ForEach(plans) { entry in
                    NoticePlanCard(entry: entry, isPrimary: entry.id == plans.first?.id) { open(entry) } status: { garminStatus }
                }
                if !rows.isEmpty {
                    DSLaneGroup {
                        ForEach(rows) { entry in
                            Button { open(entry) } label: {
                                NoticeRow(entry: entry)
                                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                            }
                            .buttonStyle(.cardLink)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var garminStatus: some View {
        if let app, app.trainer.sendsToGarmin, StrengthPlanEndNotifier.runsOnPhone {
            NoticeGarminRow(pending: app.trainer.pendingGarminSends(), sending: app.trainer.isSendingToGarmin) {
                Task { await app.sendPendingToGarmin() }
            }
        }
    }

    private func open(_ entry: NoticeEntry) {
        dismiss()
        if entry.id == C.liveLoopId, let url = URL(string: entry.link) {
            app?.loopNotice.dismiss()
            openURL(url)
            return
        }
        switch entry.id {
        case C.liveUpdateId: app?.appUpdate.dismiss()
        case C.liveInstalledId: app?.installNotice.dismiss()
        default: break
        }
        inbox.open(entry)
    }
}
