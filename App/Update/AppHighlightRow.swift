import SwiftUI

struct AppHighlightRow: View {
    let highlight: AppHighlight
    var showsLink = false
    var open: (URL) -> Void = { _ in }

    private typealias C = AppUpdateConstants

    var body: some View {
        HStack(alignment: .top, spacing: C.rowSpacing) {
            Image(systemName: highlight.section?.systemImage ?? C.defaultSymbol)
                .font(.system(size: C.iconSize, weight: .semibold))
                .foregroundStyle(BrandColors.accent)
                .frame(width: C.iconTileSize, height: C.iconTileSize)
                .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(highlight.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = highlight.detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.neutralText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if showsLink, let url = highlight.url, let section = highlight.section {
                    Button(AppUpdateText.link(section)) { open(url) }
                        .buttonStyle(.ds(.text))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
