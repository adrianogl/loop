import SwiftUI

struct ResetPasswordView: View {
    let model: AccountModel
    let token: String
    let close: () -> Void
    @State private var password = ""
    @State private var confirmation = ""
    @State private var localError: String?

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    var body: some View {
        AccountEntryWordmark()
        DSAnswerHeadline(primary: E.resetHeadline, secondary: E.resetHeadlineDetail)
        DSLaneGroup {
            DSFieldLane(label: C.newPasswordLabel, placeholder: E.minimumPlaceholder, text: $password, secure: true, content: .newPassword, isInvalid: message == C.shortPassword)
            DSFieldLane(label: E.confirmShort, placeholder: E.repeatPlaceholder, text: $confirmation, secure: true, content: .newPassword, isInvalid: message == C.mismatch)
        }
        if let status = AccountEntryText.status(error: message) {
            DSStatusLine(tone: status.tone, text: status.text)
        }
        AccountPrimaryButton(title: C.savePassword, isWorking: model.isWorking, disabled: password.isEmpty) {
            submit()
        }
        AccountEntryFooter(prompt: E.changedMind, link: C.backToLogin, action: close)
    }

    private var message: String? { localError ?? model.errorMessage }

    private func submit() {
        localError = AccountPasswordRule.problem(password: password, confirmation: confirmation)
        guard localError == nil else { return }
        Task {
            if await model.resetPassword(token: token, password: password) { close() }
        }
    }
}
