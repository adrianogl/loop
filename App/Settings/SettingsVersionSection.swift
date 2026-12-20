import SwiftUI

struct SettingsVersionSection: View {
    let summary: AppVersionSummary
    let build: String

    private typealias T = SettingsVersionText

    var body: some View {
        Section {
            row(T.installed, T.installedValue(version: summary.installed, build: build), highlighted: false)
            if let latest = T.latestValue(summary) {
                row(T.latest, latest, highlighted: summary.hasUpdate)
            }
            ForEach(summary.entries) { entry in
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    Text(T.entryTitle(entry)).font(.footnote).foregroundStyle(BrandColors.dim)
                    ForEach(entry.highlights, id: \.self) { highlight in
                        AppHighlightRow(highlight: highlight, showsLink: true) { DeepLinkCenter.shared.open($0) }
                    }
                }
                .padding(.vertical, DSSpacing.s1)
                .listRowBackground(BrandColors.card)
            }
        } header: {
            DSSectionTitle(T.title)
        }
    }

    private func row(_ label: String, _ value: String, highlighted: Bool) -> some View {
        HStack {
            Text(label).foregroundStyle(BrandColors.text)
            Spacer()
            Text(value)
                .foregroundStyle(highlighted ? BrandColors.attentionText : BrandColors.dim)
                .fontWeight(highlighted ? .semibold : .regular)
                .multilineTextAlignment(.trailing)
        }
        .listRowBackground(BrandColors.card)
    }
}
