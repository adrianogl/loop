import SwiftUI

struct MoreConnectionTile: View {
    let title: String
    let badge: MoreBadge

    var body: some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            status
                .font(.footnote.weight(badge.tone == .attention ? .semibold : .regular))
                .foregroundStyle(badge.tone == .attention ? badge.tone.color : BrandColors.dim)
        }
        .padding(.horizontal, DSSpacing.s4)
        .padding(.vertical, DSSpacing.s3)
        .frame(maxWidth: .infinity, minHeight: MoreConstants.tileHeight, alignment: .leading)
        .background(BrandColors.card, in: .rect(cornerRadius: DSRadius.medium))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.medium).strokeBorder(BrandColors.cardBorder, lineWidth: 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var status: Text {
        guard badge.tone == .good else { return Text(badge.tone.marked(badge.text)) }
        return Text(DSLaneConstants.checkMark + " ").foregroundStyle(BrandColors.accent) + Text(badge.text)
    }
}
