import RemoteSync
import SwiftUI

struct InviteSignupView: View {
    let model: AccountModel
    let token: String
    let close: () -> Void
    @State private var preview: InvitePreview?
    @State private var loaded = false
    @State private var name = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var localError: String?

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    init(model: AccountModel, token: String, close: @escaping () -> Void, preview: InvitePreview? = nil, loaded: Bool = false) {
        self.model = model
        self.token = token
        self.close = close
        _preview = State(initialValue: preview)
        _loaded = State(initialValue: loaded)
        _name = State(initialValue: preview?.name ?? "")
    }

    var body: some View {
        Group {
            if model.isSignedIn {
                TrackStateMark(state: .done)
                DSAnswerHeadline(primary: E.inviteSignedIn, secondary: C.inviteSignedInText)
                AccountPrimaryButton(title: C.close, action: close)
            } else if let preview {
                form(preview)
            } else if loaded {
                TrackStateMark(state: .pending)
                DSAnswerHeadline(primary: E.inviteExpired, secondary: expiredDetail)
                Button(C.close, action: close).buttonStyle(.ds(.secondary))
            } else {
                TrackStateMark(state: .spinning)
                DSAnswerHeadline(primary: E.inviteLoading)
            }
        }
        .task {
            guard !model.isSignedIn, preview == nil else { return }
            preview = await model.invitePreview(token: token)
            name = preview?.name ?? ""
            loaded = true
        }
    }

    private var expiredDetail: String {
        guard let error = model.errorMessage, error != C.invalidInvite else { return E.inviteExpiredDetail }
        return error
    }

    @ViewBuilder
    private func form(_ preview: InvitePreview) -> some View {
        AccountEntryWordmark()
        DSAnswerHeadline(primary: AccountEntryText.invite(from: preview.inviterName), secondary: E.inviteHeadlineDetail)
        DSLaneGroup {
            DSLane(title: E.inviteValidUntil, value: preview.expiresAt.formatted(.dateTime.day(.twoDigits).month(.twoDigits)))
            if preview.email != nil {
                DSLane(title: C.emailLabel) {
                    Text(E.inviteEmailValue).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            DSFieldLane(label: C.nameLabel, placeholder: E.namePlaceholder, text: $name, content: .name)
            DSFieldLane(label: C.passwordLabel, placeholder: E.newPasswordPlaceholder, text: $password, secure: true, content: .newPassword, isInvalid: message == C.shortPassword)
            DSFieldLane(label: E.confirmShort, placeholder: E.repeatPlaceholder, text: $confirmation, secure: true, content: .newPassword, isInvalid: message == C.mismatch)
        }
        if let status = AccountEntryText.status(error: message) {
            DSStatusLine(tone: status.tone, text: status.text)
        }
        AccountPrimaryButton(title: C.create, isWorking: model.isWorking, disabled: name.isEmpty || password.isEmpty || preview.email == nil) {
            submit(email: preview.email ?? "")
        }
    }

    private var message: String? { localError ?? model.errorMessage }

    private func submit(email: String) {
        localError = AccountPasswordRule.problem(password: password, confirmation: confirmation)
        guard localError == nil else { return }
        Task {
            if await model.signup(name: name, email: email, password: password, inviteToken: token) { close() }
        }
    }
}
