import SwiftUI

struct AccountGateView: View {
    let model: AccountModel
    @State private var screen = AccountScreen.login

    var body: some View {
        AccountEntryScroll {
            switch screen {
            case .login: LoginView(model: model, screen: $screen)
            case .signup: SignupView(model: model, screen: $screen)
            case .forgot: ForgotPasswordView(model: model, screen: $screen)
            }
        }
        .onChange(of: screen) { model.clearMessages() }
    }
}
