import SwiftUI

struct MoreAboutPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let info = AppBuildInfo()
        TrainerPlanPageFrame(title: MoreText.about) {
            SettingsVersionSection(summary: model.appUpdate.summary, build: info.build)
            LicensesSection()
            if let line = info.footerLine() {
                Text([SettingsVersionText.installedValue(version: model.appUpdate.summary.installed, build: info.build), line].joined(separator: MoreText.separator))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity)
                    .padding(.top, DSSpacing.s3)
            }
        }
    }
}
