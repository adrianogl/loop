import SwiftUI

struct VerifyEmailView: View {
    let model: AccountModel
    let token: String
    let close: () -> Void
    @State private var state = VerifyState.checking

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    init(model: AccountModel, token: String, close: @escaping () -> Void, state: VerifyState = .checking) {
        self.model = model
        self.token = token
        self.close = close
        _state = State(initialValue: state)
    }

    var body: some View {
        Group {
            switch state {
            case .checking:
                TrackStateMark(state: .spinning)
                DSAnswerHeadline(primary: E.verifying)
            case .verified:
                TrackStateMark(state: .done)
                DSAnswerHeadline(primary: E.verified, secondary: E.verifiedDetail)
                AccountPrimaryButton(title: C.continueLabel, action: close)
            case .expired:
                TrackStateMark(state: .pending)
                DSAnswerHeadline(primary: E.expired, secondary: model.isSignedIn ? E.expiredDetail : C.expiredText)
                if model.isSignedIn {
                    if let status = AccountEntryText.status(error: nil, notice: model.notice) {
                        DSStatusLine(tone: status.tone, text: status.text)
                    }
                    AccountPrimaryButton(title: C.resend, isWorking: model.isWorking) {
                        Task { await model.resendVerification() }
                    }
                    Button(C.close, action: close)
                        .buttonStyle(.ds(.text))
                        .frame(minHeight: E.minTap)
                } else {
                    AccountPrimaryButton(title: C.close, action: close)
                }
            }
        }
        .task {
            guard state == .checking else { return }
            state = await model.verifyEmail(token: token) ? .verified : .expired
        }
    }
}
