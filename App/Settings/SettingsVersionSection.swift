import SwiftUI

struct SettingsVersionSection: View {
    let summary: AppVersionSummary
    let build: String

    private typealias T = SettingsVersionText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.installedTitle).font(.caption).foregroundStyle(BrandColors.dim)
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(summary.installed).font(BrandFonts.number(T.versionSize)).foregroundStyle(BrandColors.text)
                if !build.isEmpty {
                    Text(T.build(build)).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            if summary.hasUpdate, let latest = summary.latest {
                DSStateBadge(tone: .attention, text: T.released(latest))
                Text(T.installHint).font(.footnote).foregroundStyle(BrandColors.dim)
            } else {
                DSStateBadge(tone: .good, text: T.upToDate)
            }
            ForEach(summary.entries) { entry in
                DSLaneGroup(title: T.entryTitle(entry)) {
                    ForEach(entry.highlights, id: \.self) { highlightLane($0) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func highlightLane(_ highlight: AppHighlight) -> some View {
        if let url = highlight.url {
            Button { DeepLinkCenter.shared.open(url) } label: {
                DSLane(title: highlight.title, detail: highlight.detail, showsChevron: true)
            }
            .buttonStyle(.plain)
        } else {
            DSLane(title: highlight.title, detail: highlight.detail)
        }
    }
}
