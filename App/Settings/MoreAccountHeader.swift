import RemoteSync
import SwiftUI

struct MoreAccountHeader: View {
    let user: AuthUser?
    let detail: String?

    private typealias C = MoreConstants

    var body: some View {
        HStack(spacing: C.headerSpacing) {
            MoreMonogram(name: user?.name)
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(MoreText.account).font(.headline).foregroundStyle(BrandColors.text)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            Spacer(minLength: DSSpacing.s2)
            Image(systemName: DSLaneConstants.chevron)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandColors.dim)
        }
        .padding(.vertical, DSSpacing.s3)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct MoreMonogram: View {
    let name: String?

    var body: some View {
        Text(MoreStatus.initials(name))
            .font(BrandFonts.display(MoreConstants.monogramFont))
            .foregroundStyle(BrandColors.text)
            .frame(width: MoreConstants.monogramSize, height: MoreConstants.monogramSize)
            .background(BrandColors.card, in: Circle())
            .overlay(Circle().stroke(BrandColors.line, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
