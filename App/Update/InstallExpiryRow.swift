import SwiftUI

struct InstallExpiryRow: View {
    private typealias C = NoticeInboxViewConstants

    let notice: InstallExpiryNotice

    private var tint: Color { notice.isLastDay ? BrandColors.danger : BrandColors.attentionText }

    var body: some View {
        HStack(spacing: C.rowSpacing) {
            Image(systemName: InstallExpiryConstants.warningSymbol)
                .font(.system(size: C.iconSymbolSize, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: C.iconSize, height: C.iconSize)
                .background(tint.opacity(C.toneFillOpacity), in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(notice.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(notice.detail).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            CardLinkChevron()
        }
        .padding(.vertical, C.rowVerticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
