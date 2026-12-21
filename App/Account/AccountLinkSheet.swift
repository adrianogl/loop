import SwiftUI

struct AccountLinkSheet: View {
    let model: AccountModel
    let link: AccountLink
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AccountEntryScroll {
            Group {
                switch link {
                case .invite(let token): InviteSignupView(model: model, token: token, close: close)
                case .verify(let token): VerifyEmailView(model: model, token: token, close: close)
                case .reset(let token): ResetPasswordView(model: model, token: token, close: close)
                }
            }
        }
        .safeAreaPadding(.top, AccountEntryConstants.sheetTop)
    }

    private func close() {
        model.pendingLink = nil
        dismiss()
    }
}
