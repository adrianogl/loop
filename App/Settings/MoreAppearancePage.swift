import SwiftUI

struct MoreAppearancePage: View {
    @AppStorage(AppConstants.appearanceDefaultsKey, store: .standard) private var appearance = AppearanceOption.system.rawValue
    @AppStorage(AppIconConstants.defaultsKey, store: .standard) private var iconStyle = AppIconStyle.system.rawValue

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.appearance) {
            DSSectionTitle(AppearancePageConstants.modeTitle)
            DSSegmentBar(options: AppearanceOption.allCases.map { DSSegmentOption(value: $0.rawValue, title: $0.title) }, selection: $appearance, neutral: true)
            footer(AppearancePageConstants.modeFooter)
            DSSectionTitle(AppIconConstants.sectionTitle).padding(.top, DSSpacing.s3)
            AppIconStylePicker(selection: $iconStyle)
                .onChange(of: iconStyle) { _, raw in AppIconSwitcher.apply(AppIconStyle.stored(raw)) }
            footer(AppIconConstants.sectionFooter)
        }
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
