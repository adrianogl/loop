import SwiftUI

struct AskIntelligenceLink: View {
    @Environment(AppModel.self) private var app: AppModel?
    let title: String
    var isPrimary = false
    let action: () -> Void

    var body: some View {
        if WorkoutChatEngine.isAvailable || app?.gemini.isOn == true {
            if isPrimary {
                Button(title, action: action)
                    .buttonStyle(.ds(.primary))
            } else {
                Button(action: action) { DSLaneLink(title: title) }
                    .buttonStyle(.cardLink)
            }
        } else {
            Text(ChatSharingConstants.askUnavailable)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
