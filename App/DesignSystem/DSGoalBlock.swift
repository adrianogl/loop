import SwiftUI

struct DSGoalBlock: View {
    let title: String
    var titleFont: Font = .subheadline.weight(.medium)
    var gap: String?
    let today: Double?
    let target: Double?
    var leading: String?
    var trailing: String?

    private typealias C = DSGoalBlockConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) {
            pair(
                Text(title).font(titleFont).foregroundStyle(target == nil ? BrandColors.dim : BrandColors.text),
                gap.map { Text($0).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent) }
            )
            bar
            if leading != nil || trailing != nil {
                pair(
                    Text(leading ?? "").font(.footnote).foregroundStyle(BrandColors.dim),
                    trailing.map { Text($0).font(.footnote).foregroundStyle(BrandColors.dim) }
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var bar: some View {
        if let today, let target {
            DSGoalBar(today: today, target: target)
        } else {
            Capsule()
                .strokeBorder(BrandColors.dim, style: StrokeStyle(lineWidth: 1, dash: C.dash))
                .opacity(C.emptyOpacity)
                .frame(height: DSGoalBarConstants.height)
                .accessibilityHidden(true)
        }
    }

    private func pair(_ first: Text, _ second: Text?) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                first.lineLimit(1)
                Spacer(minLength: DSSpacing.s2)
                second?.lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 2) {
                first
                second
            }
        }
    }
}
