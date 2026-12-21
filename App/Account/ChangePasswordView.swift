import SwiftUI

struct ChangePasswordView: View {
    let model: AccountModel
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var next = ""
    @State private var confirmation = ""
    @State private var endOthers = true
    @State private var localError: String?

    private typealias C = AccountConstants

    var body: some View {
        TrainerPlanPageFrame(title: C.changePasswordTitle) {
            DSTextField(label: C.currentPasswordLabel, text: $current, secure: true, content: .password)
            DSTextField(label: C.newPasswordLabel, text: $next, secure: true, content: .newPassword)
            DSTextField(label: C.confirmNewLabel, text: $confirmation, secure: true, content: .newPassword)
            Text(C.newPasswordHint).font(.footnote).foregroundStyle(BrandColors.dim)
            DSLaneGroup {
                DSLaneToggle(title: C.endOthers, isOn: $endOthers)
            }
            Button(C.savePassword) { submit() }
                .buttonStyle(.ds(.primary))
                .disabled(current.isEmpty || next.isEmpty || model.isWorking)
            AccountStatusLine(error: localError ?? model.errorMessage, notice: nil)
        }
    }

    private func submit() {
        localError = nil
        guard next.count >= C.passwordMinLength else {
            localError = C.shortPassword
            return
        }
        guard next == confirmation else {
            localError = C.mismatch
            return
        }
        Task {
            if await model.changePassword(current: current, next: next, endOtherSessions: endOthers) { dismiss() }
        }
    }
}
