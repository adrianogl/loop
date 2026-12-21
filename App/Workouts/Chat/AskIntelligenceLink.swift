import SwiftUI

struct AskIntelligenceLink: View {
    let title: String
    var isPrimary = false
    let action: () -> Void

    var body: some View {
        if WorkoutChatEngine.isAvailable {
            if isPrimary {
                Button(title, action: action)
                    .buttonStyle(.ds(.primary))
            } else {
                Button(action: action) { DSLaneLink(title: title) }
                    .buttonStyle(.cardLink)
            }
        } else {
            Text(WorkoutChatConstants.unavailable)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
