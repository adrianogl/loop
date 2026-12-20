import SwiftUI

struct AccentThemePicker: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: DSSpacing.s2) {
            ForEach(AccentTheme.allCases) { theme in
                Button { selection = theme.rawValue } label: {
                    AccentThemeCard(theme: theme, isSelected: AccentTheme.stored(selection) == theme)
                }
                .buttonStyle(.cardLink)
                .environment(\.accentTheme, theme)
            }
        }
    }
}

struct AccentThemeCard: View {
    let theme: AccentTheme
    let isSelected: Bool

    private typealias C = AccentThemeConstants

    var body: some View {
        let shape = ConcentricRectangle.dsInner
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            LoopWordmark(size: C.previewLogoSize)
            DSProgressBar(value: C.previewShare)
            DSChip(text: C.sampleChip, tone: .accent, style: .solid)
            Text(C.sampleButton)
                .font(.caption.weight(.bold))
                .foregroundStyle(BrandColors.onAccent)
                .frame(maxWidth: .infinity, minHeight: 26)
                .background(BrandColors.accentFill, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(theme.title).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
                Text(theme.subtitle).font(.caption2).foregroundStyle(BrandColors.dim)
            }
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.card, in: shape)
        .overlay(shape.stroke(isSelected ? BrandColors.accentFill : BrandColors.cardBorder, lineWidth: isSelected ? 2 : 1))
        .overlay(alignment: .topTrailing) {
            if isSelected {
                Image(systemName: "checkmark")
                    .font(BrandFonts.symbol(C.checkSymbolSize))
                    .foregroundStyle(BrandColors.onAccent)
                    .frame(width: 20, height: 20)
                    .background(BrandColors.accentFill, in: Circle())
                    .padding(DSSpacing.s2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct AccentThemePreview: View {
    private typealias C = AccentThemeConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSCardLabel(C.previewReadiness)
                HStack(spacing: DSSpacing.s3) {
                    DSTrackOval(state: .score(C.previewScore), width: DSTrackOvalConstants.compactWidth)
                    Text(C.previewVerdict).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                }
                CardLinkFooter(title: CardLinkConstants.details)
            }
            .brandCard()
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                Text(C.previewWeek).font(.subheadline).foregroundStyle(BrandColors.text)
                DSProgressBar(value: C.previewShare)
                HStack(spacing: 6) {
                    DSChip(text: C.previewOnPace, tone: .accent)
                    DSChip(text: C.sampleChip, tone: .accent, style: .solid)
                    DSChip(text: C.previewStrength, tone: .strength)
                }
                CardLinkFooter(title: CardLinkConstants.week)
            }
            .brandCard()
            Text(C.previewSend)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BrandColors.onAccent)
                .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height)
                .background(BrandColors.accentFill, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
        }
        .accessibilityHidden(true)
    }
}
