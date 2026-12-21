import SwiftUI

struct ProfileAvatar: View {
    let image: UIImage?
    let name: String?
    let size: CGFloat
    var attention = false

    private typealias C = ProfileConstants

    var body: some View {
        content
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(BrandColors.line, lineWidth: 1))
            .overlay(alignment: .topTrailing) {
                if attention {
                    Circle()
                        .fill(BrandColors.attention)
                        .frame(width: size * C.dotRatio, height: size * C.dotRatio)
                        .overlay(Circle().stroke(BrandColors.background, lineWidth: C.dotBorder))
                        .offset(x: -size * C.dotInsetRatio, y: size * C.dotInsetRatio)
                        .accessibilityLabel(ProfileText.attention)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(ProfileText.photoLabel)
    }

    @ViewBuilder
    private var content: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            Text(MoreStatus.initials(name))
                .font(BrandFonts.display(size * C.initialsRatio))
                .foregroundStyle(BrandColors.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(BrandColors.avatar)
        }
    }
}
