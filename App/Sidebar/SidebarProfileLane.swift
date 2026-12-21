import SwiftUI

struct SidebarProfileLane: View {
    @Environment(AppModel.self) private var model
    let selected: Bool
    let open: () -> Void

    private typealias C = ProfileConstants

    var body: some View {
        Button(action: open) {
            HStack(spacing: DSLaneConstants.spacing) {
                ProfileAvatar(image: model.profilePhoto.image, name: model.account.user?.name, size: C.smallSize, attention: model.moreNeedsAttention)
                VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                    Text(model.account.user?.name ?? MoreText.account)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .lineLimit(1)
                    Text(AppSection.more.title)
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                }
                Spacer(minLength: 0)
                Image(systemName: DSLaneConstants.chevron)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandColors.dim)
            }
            .padding(.vertical, DSLaneConstants.verticalPadding)
            .padding(.horizontal, DSSpacing.s2)
            .background(selected ? BrandColors.iconTile : Color.clear, in: .rect(cornerRadius: DSRadius.small))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .padding(.horizontal, DSSpacing.s2)
        .accessibilityLabel(ProfileText.openProfile)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
