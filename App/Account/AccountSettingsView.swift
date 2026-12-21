import SwiftUI

struct AccountSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var confirmsDelete = false

    private typealias C = AccountConstants
    private var model: AccountModel { app.account }

    var body: some View {
        TrainerPlanPageFrame(title: C.accountTitle) {
            HStack(spacing: MoreConstants.headerSpacing) {
                MoreMonogram(name: model.user?.name)
                VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                    Text(C.accountTitle).font(.headline).foregroundStyle(BrandColors.text)
                    if let detail = MoreStatus.account(syncTitle: nil, devices: model.sessions.count, admin: model.user?.isAdmin == true) {
                        Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                }
            }
            profile
            RemoteSyncSection(model: app.remoteSync, part: .sync)
            if model.user?.isAdmin == true {
                DSLaneGroup(title: MoreText.invitesRow) {
                    NavigationLink(value: MorePage.invites) {
                        DSLane(title: InvitesConstants.summary, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
            security
            LocalDataSection()
            exit
        }
        .task {
            name = model.user?.name ?? ""
            await model.refresh()
            name = model.user?.name ?? name
        }
    }

    private var profile: some View {
        DSLaneGroup(title: AccountConstants.profileSection, first: true) {
            DSLane(title: C.nameLabel) {
                TextField(C.nameLabel, text: $name)
                    .textContentType(.name)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(BrandColors.text)
                    .onSubmit { Task { await model.rename(name) } }
            }
            DSLane(title: C.emailLabel, detail: model.user?.emailVerified == false ? nil : C.verified) {
                Text(model.user?.email ?? "").font(.subheadline).foregroundStyle(BrandColors.dim).lineLimit(1).minimumScaleFactor(DSFieldConstants.minimumScale)
            }
            if model.user?.emailVerified == false {
                DSStatusLine(tone: .attention, text: C.unverified, actionTitle: C.resend) { Task { await model.resendVerification() } }
                    .padding(.vertical, DSSpacing.s2)
            }
        }
    }

    private var security: some View {
        DSLaneGroup(title: AccountConstants.securitySection) {
            NavigationLink { ChangePasswordView(model: model) } label: {
                DSLane(title: C.changePasswordTitle, showsChevron: true)
            }
            .buttonStyle(.plain)
            ForEach(model.sessions) { session in
                DSLane(title: session.device, detail: session.current ? C.activeSession : C.seen(session.lastSeenAt)) {
                    if session.current {
                        Text(C.thisDevice).font(.subheadline).foregroundStyle(BrandColors.dim)
                    } else {
                        Button(C.endSession) { Task { await model.endSession(session.id) } }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BrandColors.accent)
                            .buttonStyle(.plain)
                            .frame(minHeight: DSLaneConstants.minHeight)
                    }
                }
            }
        }
    }

    private var exit: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSLaneGroup(title: AccountConstants.exitSection) {
                DSLaneAction(title: C.signOut) { Task { await model.signOut() } }
                DSLaneAction(title: C.deleteAccount, role: .destructive) { confirmsDelete = true }
            }
            .confirmationDialog(C.deleteConfirmTitle, isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button(C.deleteAccount, role: .destructive) { Task { _ = await model.deleteAccount() } }
                Button(C.cancel, role: .cancel) {}
            } message: {
                Text(C.deleteConfirmText)
            }
            AccountStatusLine(error: model.errorMessage, notice: model.notice)
            Text(C.deleteNote).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }
}
