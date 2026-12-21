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
    var title: String?
    let text: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: DSStateBadgeConstants.lineSpacing) {
            if let title {
                Text(marked(title))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tone == nil ? BrandColors.text : color)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(spoken(title))
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(marked(text))
                    .font(.footnote)
                    .foregroundStyle(color)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(spoken(text))
            }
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

    private var color: Color {
        tone == .neutral || tone == nil ? BrandColors.dim : tone?.color ?? BrandColors.dim
    }

    private func marked(_ line: String) -> String {
        tone.map { $0.mark + DSStateBadgeConstants.separator + line } ?? line
    }

    private func spoken(_ line: String) -> String {
        guard let spoken = tone?.spokenName else { return line }
        return spoken + DSStateBadgeConstants.spokenSeparator + line
    }
}
