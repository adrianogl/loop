import SwiftUI

struct SignupView: View {
    let model: AccountModel
    @Binding var screen: AccountScreen
    @State private var step = AccountSignupStep.identity
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var localError: String?

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    init(model: AccountModel, screen: Binding<AccountScreen>, step: AccountSignupStep = .identity) {
        self.model = model
        _screen = screen
        _step = State(initialValue: step)
    }

    var body: some View {
        AccountEntryTopBar(trailing: AccountEntryText.step(step), back: back)
        DSStepBar(count: E.signupSteps, current: step.rawValue)
        AccountEntryWordmark()
        switch step {
        case .identity: identity
        case .password: passwordStep
        }
    }

    private var message: String? { localError ?? model.errorMessage }

    @ViewBuilder
    private var identity: some View {
        DSAnswerHeadline(primary: E.signupHeadline, secondary: E.signupHeadlineDetail)
        DSLaneGroup {
            DSFieldLane(label: C.nameLabel, placeholder: E.namePlaceholder, text: $name, content: .name, isInvalid: message == C.invalidName)
            DSFieldLane(label: C.emailLabel, placeholder: E.inviteEmailPlaceholder, text: $email, content: .username, keyboard: .emailAddress, isInvalid: message.map(AccountEntryText.identityMessages.contains) == true && message != C.invalidName)
            if model.legacyKey?() != nil {
                DSLane(title: E.legacyLane) {
                    Text(E.legacyValue).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
        }
        if let status = AccountEntryText.status(error: message) {
            DSStatusLine(tone: status.tone, text: status.text)
        }
        Button(E.continueLabel, action: proceed)
            .buttonStyle(.ds(.primary))
            .disabled(name.isEmpty || email.isEmpty)
        AccountEntryFooter(prompt: C.haveAccount, link: C.enter) { screen = .login }
    }

    @ViewBuilder
    private var passwordStep: some View {
        DSAnswerHeadline(primary: E.passwordHeadline, secondary: E.passwordHeadlineDetail)
        DSLaneGroup {
            DSFieldLane(label: C.passwordLabel, placeholder: E.newPasswordPlaceholder, text: $password, secure: true, content: .newPassword, isInvalid: message == C.shortPassword)
            DSFieldLane(label: E.confirmShort, placeholder: E.repeatPlaceholder, text: $confirmation, secure: true, content: .newPassword, isInvalid: message == C.mismatch)
        }
        if let status = AccountEntryText.status(error: message) {
            DSStatusLine(tone: status.tone, text: status.text)
        }
        AccountPrimaryButton(title: C.create, isWorking: model.isWorking, disabled: password.isEmpty) {
            submit()
        }
    }

    private func back() {
        switch step {
        case .identity: screen = .login
        case .password: move(to: .identity)
        }
    }

    private func proceed() {
        guard AccountEntryText.isEmailShaped(email) else {
            localError = C.invalidEmail
            return
        }
        move(to: .password)
    }

    private func move(to next: AccountSignupStep) {
        localError = nil
        model.clearMessages()
        step = next
    }

    private func submit() {
        localError = AccountPasswordRule.problem(password: password, confirmation: confirmation)
        guard localError == nil else { return }
        Task {
            let created = await model.signup(name: name, email: email, password: password)
            if !created, let error = model.errorMessage, AccountEntryText.identityMessages.contains(error) {
                step = .identity
            }
        }
    }
}
