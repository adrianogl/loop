import SwiftUI

struct LoopMoreRow: View {
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: DSSpacing.s3) {
                Image(systemName: LoopNoticeConstants.moreIcon)
                    .font(.system(size: MoreConstants.iconSymbolSize, weight: .semibold))
                    .foregroundStyle(BrandColors.onAccent)
                    .frame(width: AppConstants.moreIconSize, height: AppConstants.moreIconSize)
                    .background(BrandColors.accentFill, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(LoopNoticeText.download).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(LoopNoticeText.moreSubtitle).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Spacer(minLength: 0)
                CardLinkBadge()
            }
        }
        .buttonStyle(.plain)
    }
}
