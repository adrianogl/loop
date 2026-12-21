import SwiftUI

struct GarminAccountSection: View {
    let model: GarminAccountModel
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var confirmsDisconnect = false

    private typealias C = GarminAccountConstants

    var body: some View {
        DSLaneGroup(title: C.sectionTitle, first: true) {
            DSLane(title: GarminSettingsText.stateRow) {
                DSStateBadge(tone: model.isSignedIn ? .good : .bad, text: model.isSignedIn ? MoreText.badgeConnected : MoreText.badgeDisconnected)
            }
        }
        .toolbar {
            if model.isSignedIn {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(C.disconnect, role: .destructive) { confirmsDisconnect = true }
                    } label: {
                        Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                    }
                }
            }
        }
        .confirmationDialog(C.disconnectTitle, isPresented: $confirmsDisconnect, titleVisibility: .visible) {
            Button(C.disconnect, role: .destructive) { model.signOut() }
            Button(C.cancel, role: .cancel) {}
        } message: {
            Text(C.disconnectMessage)
        }
        if !model.isSignedIn {
            if case .needsCode = model.phase {
                DSTextField(label: C.codePlaceholder, text: $code, content: .oneTimeCode, keyboard: .numberPad)
                Button(C.confirmCode) { Task { await model.verify(code: code) } }
                    .buttonStyle(.ds(.primary))
                    .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty)
            } else {
                DSTextField(label: C.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
                DSTextField(label: C.passwordPlaceholder, text: $password, secure: true, content: .password)
                Button(model.phase == .working ? C.signingIn : C.signIn) {
                    Task {
                        await model.signIn(email: email, password: password)
                        password = ""
                    }
                }
                .buttonStyle(.ds(.primary))
                .disabled(model.phase == .working || email.isEmpty || password.isEmpty)
            }
        }
        if let message = model.message {
            DSStatusLine(tone: model.messageIsInfo ? nil : .bad, text: message)
        }
        if !model.isSignedIn {
            Text(C.footer).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }
}
