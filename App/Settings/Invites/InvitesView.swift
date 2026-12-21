import RemoteSync
import SwiftUI

struct InvitesView: View {
    @State private var model: InvitesModel
    @State private var showsNew = false
    @State private var removing: AdminUser?
    @State private var deleting: AdminInvite?

    private typealias C = InvitesConstants

    init(account: AccountModel) {
        _model = State(initialValue: InvitesModel(client: { account.adminClient() }))
    }

    var body: some View {
        TrainerPlanPageFrame(title: C.title) { content }
            .refreshable { await model.load() }
    }

    @ViewBuilder
    private var content: some View {
        counters
            .task { await model.load() }
            .sheet(isPresented: $showsNew) { NewInviteSheet(model: model) }
            .sheet(item: $model.delivery) { delivery in InviteDeliverySheet(delivery: delivery) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showsNew = true } label: { Image(systemName: C.addSymbol) }
                        .accessibilityLabel(C.newInvite)
                }
            }
            .confirmationDialog(
                String(format: C.removeTitle, removing?.name ?? ""),
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible
            ) {
                Button(C.removeAction, role: .destructive) {
                    if let user = removing { Task { await model.remove(user) } }
                }
                Button(C.keep, role: .cancel) {}
            } message: {
                Text(C.removeText)
            }
            .confirmationDialog(
                String(format: C.deleteTitle, deleting?.name ?? ""),
                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                titleVisibility: .visible
            ) {
                Button(C.deleteConfirm, role: .destructive) {
                    if let invite = deleting { Task { await model.delete(invite) } }
                }
                Button(C.keep, role: .cancel) {}
            } message: {
                Text(C.deleteText)
            }
        AccountStatusLine(error: model.errorMessage, notice: nil)
        if let snapshot = model.snapshot {
            requests(snapshot.requests)
            invites(snapshot.invites)
            people(snapshot.users)
        }
        Button(C.newInvite) { showsNew = true }
            .buttonStyle(.ds(.primary))
    }

    private var counters: some View {
        let overview = model.snapshot?.overview
        let requests = model.snapshot?.requests.count ?? 0
        return HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s5) {
            counter("\(overview?.accounts ?? 0)/\(overview?.maxAccounts ?? 0)", C.accounts, tint: BrandColors.text)
            counter("\(overview?.pendingInvites ?? 0)", C.pending, tint: BrandColors.text)
            counter("\(requests)", requests == 1 ? C.requestOne : C.requestMany, tint: requests > 0 ? BrandColors.attentionText : BrandColors.text)
            Spacer(minLength: 0)
        }
        .redacted(reason: model.snapshot == nil ? .placeholder : [])
    }

    private func counter(_ value: String, _ label: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1) {
            Text(value).font(BrandFonts.number(C.counterSize)).foregroundStyle(tint)
            Text(label).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    @ViewBuilder
    private func requests(_ items: [AdminInviteRequest]) -> some View {
        DSSectionTitle(C.requestsTitle).padding(.top, DSSpacing.s2)
        if items.isEmpty {
            DSStatusLine(tone: nil, text: C.noRequests + MoreText.sentenceEnd + C.noRequestsText)
        }
        ForEach(items) { request in
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(request.name).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Spacer(minLength: DSSpacing.s2)
                    Text(InvitesText.relative(request.createdAt)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Text([request.email, request.watch].filter { !$0.isEmpty }.joined(separator: MoreText.separator))
                    .font(.caption).foregroundStyle(BrandColors.dim)
                if !request.message.isEmpty {
                    Text(InvitesText.quoted(request.message)).font(.subheadline).foregroundStyle(BrandColors.text)
                }
                HStack(spacing: DSSpacing.s5) {
                    Button(C.inviteAction) { Task { await model.invite(request) } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                    Button(C.declineAction) { Task { await model.decline(request) } }
                        .font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                .buttonStyle(.plain)
                .frame(minHeight: DSLaneConstants.minHeight)
                .disabled(model.isWorking)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        }
    }

    private func invites(_ items: [AdminInvite]) -> some View {
        DSLaneGroup(title: C.invitesTitle) {
            if items.isEmpty {
                DSLane(title: C.noInvites, detail: C.noInvitesText)
            }
            ForEach(items) { invite in
                Menu {
                    if invite.status != .accepted {
                        Button(C.renewAction) { Task { await model.renew(invite) } }
                    }
                    if invite.status == .accepted {
                        Button(C.installCodeAction) { Task { await model.sendInstallCode(invite) } }
                    }
                    if invite.status == .pending {
                        Button(C.cancelAction, role: .destructive) { Task { await model.cancel(invite) } }
                    }
                    if invite.status != .accepted {
                        Button(C.deleteAction, role: .destructive) { deleting = invite }
                    }
                } label: {
                    DSLane(title: invite.name, detail: ([invite.channel.title, InvitesText.detail(invite)] + [InvitesText.downloads(invite)].compactMap { $0 }).joined(separator: MoreText.separator)) {
                        DSStateBadge(tone: InvitesText.tone(invite.status), text: InvitesText.status(invite.status).lowercased())
                        Text(C.moreMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.dim)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func people(_ users: [AdminUser]) -> some View {
        DSLaneGroup(title: C.peopleTitle) {
            ForEach(users) { user in
                if user.admin {
                    DSLane(title: user.name, detail: InvitesText.person(user), value: C.adminBadge, color: BrandColors.dim, style: .text)
                } else {
                    Menu {
                        Button(C.removeAction, role: .destructive) { removing = user }
                    } label: {
                        DSLane(title: user.name, detail: InvitesText.person(user)) {
                            Text(C.moreMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.dim)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
