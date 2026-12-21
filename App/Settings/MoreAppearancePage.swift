import SwiftUI

struct MoreAppearancePage: View {
    @AppStorage(AppConstants.appearanceDefaultsKey, store: .standard) private var appearance = AppearanceOption.system.rawValue
    @AppStorage(AccentThemeConstants.defaultsKey, store: .standard) private var accentTheme = AccentTheme.pista.rawValue
    @AppStorage(AppIconConstants.defaultsKey, store: .standard) private var iconStyle = AppIconStyle.system.rawValue

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.appearance) {
            DSSectionTitle(AccentThemeConstants.modeTitle)
            DSSegmentBar(options: AppearanceOption.allCases.map { DSSegmentOption(value: $0.rawValue, title: $0.title) }, selection: $appearance, neutral: true)
            footer(AccentThemeConstants.modeFooter)
            DSLaneGroup(title: AccentThemeConstants.colorTitle) {
                AccentThemePicker(selection: $accentTheme)
                    .onChange(of: accentTheme) { _, raw in AppIconSwitcher.apply(AccentTheme.stored(raw), style: AppIconStyle.stored(iconStyle)) }
            }
            footer(AccentThemeConstants.colorFooter)
            DSSectionTitle(AppIconConstants.sectionTitle).padding(.top, DSSpacing.s3)
            AppIconStylePicker(selection: $iconStyle, theme: AccentTheme.stored(accentTheme))
                .onChange(of: iconStyle) { _, raw in AppIconSwitcher.apply(AccentTheme.stored(accentTheme), style: AppIconStyle.stored(raw)) }
            footer(AppIconConstants.sectionFooter)
            DSSectionTitle(AccentThemeConstants.previewTitle).padding(.top, DSSpacing.s3)
            AccentThemePreview()
        }
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
