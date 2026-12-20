import SwiftUI

struct ScoreLoadingInline: View {
    private typealias C = ScoreLoadingConstants

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ScoreSpinner(size: C.inlineSize, lineWidth: C.inlineLine)
            Text(C.caption)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(C.accessibility)
    }
}

struct ScoreLoadingBadge: View {
    private typealias C = ScoreLoadingConstants

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            ScoreSpinner(size: C.badgeSize, lineWidth: C.badgeLine)
            Text(C.badgeCaption)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(C.accessibility)
    }
}
