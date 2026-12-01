import SwiftUI

struct MoreAboutPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let info = AppBuildInfo()
        MoreForm(title: MoreText.about) {
            SettingsVersionSection(summary: model.appUpdate.summary, build: info.build)
            LicensesSection()
            if let line = info.footerLine() {
                Text([SettingsVersionText.installedValue(version: model.appUpdate.summary.installed, build: info.build), line].joined(separator: MoreText.separator))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 12, trailing: 0))
            }
        }
    }
}
