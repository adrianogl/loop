import SwiftUI

struct NoticeBellButton: View {
    private typealias C = NoticeInboxViewConstants

    @Environment(NoticeInboxModel.self) private var inbox: NoticeInboxModel?
    @Environment(AppModel.self) private var app: AppModel?
    @State private var showsList = false

    var body: some View {
        if let inbox {
            let live = liveItems
            let unread = inbox.unreadCount + live.unreadCount
            Button {
                inbox.reload()
                showsList = true
            } label: {
                Image(systemName: C.bellSymbol)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(BrandColors.text)
                    .frame(width: C.bellTapSize, height: C.bellTapSize)
                    .overlay(alignment: .topTrailing) { badge(unread) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(NoticeInboxText.bellLabel(unread: unread))
            .dsModal(isPresented: $showsList) {
                NoticeInboxView(inbox: inbox, live: liveItems)
            }
        }
    }

    private var liveItems: NoticeLiveItems {
        guard let app else { return NoticeLiveItems() }
        return NoticeInboxText.liveItems(
            update: app.appUpdate.update, showsUpdate: app.appUpdate.showsNotice,
            installed: app.installNotice.card, showsInstalled: app.installNotice.showsCard,
            loopURL: app.appUpdate.loopURL, showsLoop: app.loopNotice.showsCard, storeError: app.storeError
        )
    }

    @ViewBuilder
    private func badge(_ count: Int) -> some View {
        if count > 0 {
            Text(NoticeInboxText.badge(count))
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(BrandColors.onAccent)
                .padding(.horizontal, C.bellBadgePadding)
                .frame(minWidth: C.bellBadgeHeight, minHeight: C.bellBadgeHeight)
                .background(BrandColors.accentFill, in: Capsule())
                .overlay(Capsule().strokeBorder(BrandColors.background, lineWidth: C.bellBadgeOutline))
                .offset(x: -C.bellBadgeInset, y: C.bellBadgeInset)
                .accessibilityHidden(true)
        }
    }
}
