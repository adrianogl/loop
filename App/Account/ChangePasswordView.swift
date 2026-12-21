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
            DSLaneGroup {
                DSFieldLane(placeholder: C.currentPasswordLabel, text: $current, secure: true, content: .password)
                DSFieldLane(placeholder: C.newPasswordLabel, text: $next, secure: true, content: .newPassword)
                DSFieldLane(placeholder: C.confirmNewLabel, text: $confirmation, secure: true, content: .newPassword)
            }
            Text(C.newPasswordHint).font(.footnote).foregroundStyle(BrandColors.dim)
            DSLaneGroup {
                DSLaneToggle(title: C.endOthers, isOn: $endOthers)
            }
            Button(C.savePassword) { submit() }
                .buttonStyle(.ds(.primary))
                .disabled(current.isEmpty || next.isEmpty || model.isWorking)
            if let status = AccountEntryText.status(error: localError ?? model.errorMessage) {
                DSStatusLine(tone: status.tone, text: status.text)
            }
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
