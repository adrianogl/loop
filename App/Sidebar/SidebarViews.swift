import SwiftUI

struct SidebarHeader: View {
    var body: some View {
        LoopWordmark(size: SidebarConstants.wordmarkSize)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DSSpacing.s2)
            .accessibilityLabel(LoopWordmarkConstants.name)
    }
}

struct SidebarFooter: View {
    let open: (String) -> Void
    @Environment(AppModel.self) private var model

    private typealias C = SidebarConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                DSSectionTitle(C.planTitle).padding(.horizontal, DSSpacing.s2)
                ForEach(C.shortcuts) { shortcut in
                    Button { open(shortcut.url) } label: {
                        Label(shortcut.title, systemImage: shortcut.systemImage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, DSSpacing.s2)
                            .padding(.horizontal, DSSpacing.s2)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(BrandColors.text)
                }
            }
            if let summary = SidebarWeekText.summary(model.trainer) {
                SidebarWeekCard(summary: summary)
            }
            SidebarRaceCard()
        }
        .padding(.top, DSSpacing.s3)
    }
}

struct SidebarWeekCard: View {
    let summary: SidebarWeekSummary

    private typealias C = SidebarConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            DSSectionTitle(C.weekTitle)
            Text(SidebarWeekText.kilometers(summary))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .monospacedDigit()
            Capsule().fill(BrandColors.line)
                .frame(height: C.progressHeight)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(BrandColors.accent).frame(width: proxy.size.width * summary.progress)
                    }
                }
            Text(SidebarWeekText.workouts(summary))
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
            if let next = summary.next {
                Text(next)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .padding(.horizontal, DSSpacing.s2)
    }
}
