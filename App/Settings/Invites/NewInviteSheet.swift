import RemoteSync
import SwiftUI

struct NewInviteSheet: View {
    let model: InvitesModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var channel = InviteChannel.email
    @State private var email = ""

    private typealias C = InvitesConstants

    var body: some View {
        NavigationStack {
            TrainerPlanPageFrame(title: C.newInvite) {
                DSLaneGroup {
                    DSFieldLane(placeholder: C.nameLabel, text: $name, content: .name)
                }
                DSSectionTitle(C.channelLabel).padding(.top, DSSpacing.s2)
                DSSegmentBar(options: InviteChannel.allCases.map { DSSegmentOption(value: $0, title: $0.title) }, selection: $channel, neutral: true)
                if channel == .email {
                    DSLaneGroup {
                        DSFieldLane(placeholder: C.emailLabel, text: $email, content: .emailAddress, keyboard: .emailAddress)
                    }
                }
                Text(C.hint).font(.footnote).foregroundStyle(BrandColors.dim)
                if let status = AccountEntryText.status(error: model.errorMessage) {
                    DSStatusLine(tone: status.tone, text: status.text)
                }
                Button(channel == .email ? C.send : C.create) {
                    Task { if await model.create(name: name, channel: channel, email: email) { dismiss() } }
                }
                .buttonStyle(.ds(.primary))
                .disabled(!canSend || model.isWorking)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(C.cancel) { dismiss() } }
            }
        }
    }

    private var canSend: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (channel != .email || email.contains("@"))
    }
}
