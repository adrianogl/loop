import SwiftUI

struct LoginView: View {
    let model: AccountModel
    @Binding var screen: AccountScreen
    @State private var email = ""
    @State private var password = ""

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    var body: some View {
        AccountEntryWordmark(large: true)
        DSAnswerHeadline(primary: E.loginHeadline, secondary: E.loginHeadlineDetail)
            .padding(.top, E.headlineTop - E.sectionSpacing)
        if model.errorMessage == nil, let notice = model.notice {
            DSStatusLine(tone: .good, text: notice)
        }
        DSLaneGroup {
            DSFieldLane(label: C.emailLabel, placeholder: E.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
            DSFieldLane(label: C.passwordLabel, placeholder: E.passwordPlaceholder, text: $password, secure: true, content: .password) {
                Button(E.forgotShort) { screen = .forgot }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minWidth: E.minTap, minHeight: E.minTap)
                    .contentShape(Rectangle())
                    .accessibilityLabel(C.forgotLink)
            }
        }
        if let status = AccountEntryText.status(error: model.errorMessage) {
            DSStatusLine(tone: status.tone, text: status.text)
        }
        AccountPrimaryButton(title: C.enter, isWorking: model.isWorking, disabled: email.isEmpty || password.isEmpty) {
            Task { _ = await model.login(email: email, password: password) }
        }
        AccountEntryFooter(prompt: C.noAccount, link: C.create) { screen = .signup }
    }
}
