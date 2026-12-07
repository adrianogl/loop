import SwiftUI

struct InstalledNotice: View {
    let card: InstalledCard
    let open: (URL) -> Void
    let dismiss: () -> Void

    private typealias C = AppUpdateConstants

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
        let single = card.highlights.count == 1 ? card.highlights.first : nil
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text(InstallNoticeText.cardTitle(card))
                    .font(.caption.weight(.bold))
                    .tracking(1)
                    .textCase(.uppercase)
                    .foregroundStyle(BrandColors.accent)
                Spacer(minLength: DSSpacing.s2)
                Text(InstallNoticeText.installedToday)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
            }
            if card.highlights.isEmpty {
                Text(InstallNoticeText.noHighlights)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.neutralText)
            }
            ForEach(card.highlights, id: \.self) { highlight in
                AppHighlightRow(highlight: highlight, showsLink: single == nil, open: openAndDismiss)
            }
            HStack(spacing: DSSpacing.s4) {
                if let single, let url = single.url, let section = single.section {
                    Button(AppUpdateText.open(section)) { openAndDismiss(url) }
                        .buttonStyle(.ds(.primary))
                        .fixedSize()
                }
                Button(InstallNoticeText.dismiss, action: dismiss)
                    .buttonStyle(.ds(.text))
            }
        }
        .padding(BrandConstants.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.accentGlow, in: shape)
        .overlay { shape.strokeBorder(BrandColors.accent.opacity(C.accentStrokeOpacity), lineWidth: 1) }
    }

    private func openAndDismiss(_ url: URL) {
        open(url)
        dismiss()
    }
}
