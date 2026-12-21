import SwiftUI

struct DSStateBadge: View {
    let tone: DSStateTone
    let text: String

    var body: some View {
        Text(tone.mark + DSStateBadgeConstants.separator + text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tone.color)
            .multilineTextAlignment(.trailing)
            .lineLimit(2)
    }
}

struct DSStatusLine: View {
    let tone: DSStateTone?
    let text: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: DSStateBadgeConstants.lineSpacing) {
            Text(tone.map { $0.mark + DSStateBadgeConstants.separator + text } ?? text)
                .font(.footnote)
                .foregroundStyle(tone == .neutral || tone == nil ? BrandColors.dim : tone?.color ?? BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minHeight: DSStateBadgeConstants.linkHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
