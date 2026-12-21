import SwiftUI

struct ForgotPasswordView: View {
    let model: AccountModel
    @Binding var screen: AccountScreen
    @State private var email = ""
    @State private var sent = false

    private typealias C = AccountConstants
    private typealias E = AccountEntryConstants

    init(model: AccountModel, screen: Binding<AccountScreen>, sent: Bool = false) {
        self.model = model
        _screen = screen
        _sent = State(initialValue: sent)
    }

    var body: some View {
        AccountEntryTopBar { screen = .login }
        if sent {
            TrackStateMark(state: .done, width: TrackStateMarkConstants.smallWidth)
            DSAnswerHeadline(primary: E.sentHeadline, secondary: E.sentHeadlineDetail)
            Button(C.backToLogin) { screen = .login }.buttonStyle(.ds(.primary))
        } else {
            AccountEntryWordmark()
            DSAnswerHeadline(primary: E.forgotHeadline, secondary: E.forgotHeadlineDetail)
            DSLaneGroup {
                DSFieldLane(label: C.emailLabel, placeholder: E.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
            }
            if let status = AccountEntryText.status(error: model.errorMessage) {
                DSStatusLine(tone: status.tone, text: status.text)
            }
            AccountPrimaryButton(title: C.sendLink, isWorking: model.isWorking, disabled: email.isEmpty) {
                Task { sent = await model.forgotPassword(email: email) }
            }
            AccountEntryFooter(prompt: E.remembered, link: C.backToLogin) { screen = .login }
        }
    }
}
