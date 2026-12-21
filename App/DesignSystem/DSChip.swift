import SwiftUI

enum DSTone {
    case neutral, accent, attention, danger, record
    case custom(Color)

    var color: Color {
        switch self {
        case .neutral: BrandColors.dim
        case .accent: BrandColors.accent
        case .attention: BrandColors.attention
        case .danger: BrandColors.danger
        case .record: BrandColors.record
        case .custom(let color): color
        }
    }

    var textColor: Color {
        switch self {
        case .attention: BrandColors.attentionText
        default: color
        }
    }

    var fill: Color {
        switch self {
        case .accent: BrandColors.accentFill
        case .record: BrandColors.recordFill
        default: color
        }
    }
}

enum DSChipStyle {
    case soft, solid
}

struct DSChip: View {
    let text: String
    var tone: DSTone = .neutral
    var style: DSChipStyle = .soft

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(style == .solid ? BrandColors.onAccent : tone.textColor)
            .padding(.horizontal, DSChipConstants.horizontalPadding)
            .frame(height: DSChipConstants.height)
            .background(style == .solid ? tone.fill : tone.color.opacity(DSChipConstants.softOpacity), in: Capsule())
            .fixedSize()
    }
}
