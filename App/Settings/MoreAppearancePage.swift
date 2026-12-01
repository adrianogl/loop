import SwiftUI

struct MoreAppearancePage: View {
    @AppStorage(AppConstants.appearanceDefaultsKey, store: .standard) private var appearance = AppearanceOption.system.rawValue
    @AppStorage(AccentThemeConstants.defaultsKey, store: .standard) private var accentTheme = AccentTheme.pista.rawValue
    @AppStorage(AppIconConstants.defaultsKey, store: .standard) private var iconStyle = AppIconStyle.system.rawValue

    var body: some View {
        MoreForm(title: MoreText.appearance) {
            Section {
                Picker(AccentThemeConstants.modeTitle, selection: $appearance) {
                    ForEach(AppearanceOption.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                DSSectionTitle(AccentThemeConstants.modeTitle)
            } footer: {
                Text(AccentThemeConstants.modeFooter)
            }
            Section {
                AccentThemePicker(selection: $accentTheme)
                    .onChange(of: accentTheme) { _, raw in AppIconSwitcher.apply(AccentTheme.stored(raw), style: AppIconStyle.stored(iconStyle)) }
                    .dsCardRow()
            } header: {
                DSSectionTitle(AccentThemeConstants.colorTitle)
            } footer: {
                Text(AccentThemeConstants.colorFooter)
            }
            Section {
                AppIconStylePicker(selection: $iconStyle, theme: AccentTheme.stored(accentTheme))
                    .onChange(of: iconStyle) { _, raw in AppIconSwitcher.apply(AccentTheme.stored(accentTheme), style: AppIconStyle.stored(raw)) }
                    .dsCardRow()
            } header: {
                DSSectionTitle(AppIconConstants.sectionTitle)
            } footer: {
                Text(AppIconConstants.sectionFooter)
            }
            Section {
                AccentThemePreview()
                    .dsCardRow()
            } header: {
                DSSectionTitle(AccentThemeConstants.previewTitle)
            }
        }
    }
}
