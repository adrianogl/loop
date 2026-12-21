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
        .dsConfirmation(isPresented: $confirmsDisconnect, content: C.disconnectConfirmation) { model.signOut() }
        if !model.isSignedIn {
            if case .needsCode = model.phase {
                DSLaneGroup {
                    DSFieldLane(placeholder: C.codePlaceholder, text: $code, content: .oneTimeCode, keyboard: .numberPad)
                }
                Button(C.confirmCode) { Task { await model.verify(code: code) } }
                    .buttonStyle(.ds(.primary))
                    .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty)
            } else {
                DSLaneGroup {
                    DSFieldLane(placeholder: C.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
                    DSFieldLane(placeholder: C.passwordPlaceholder, text: $password, secure: true, content: .password)
                }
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
