import SwiftUI

struct TrainerWatchPage: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?
    @State private var revision = 0

    var body: some View {
        TrainerPlanPageFrame(title: WatchKindConstants.settingsTitle) {
            WatchKindPicker(selection: Binding(get: { app.watchKind ?? .garmin }, set: { app.chooseWatch($0) }))
            Text(WatchKindConstants.settingsFooter).font(.footnote).foregroundStyle(BrandColors.dim)
                .padding(.horizontal, DSSpacing.s1)
            TrainerPlanWatchCard { sheet = $0 }
                .id(revision)
            if app.watchKind?.usesGarmin != false {
                NavigationLink(value: MorePage.watchToken) {
                    TrainerPlanRow(
                        title: MoreText.watchTokenRow, value: app.remoteSync.hasWatchToken ? MoreText.tokenActive : MoreText.tokenMissing,
                        showsChevron: true, showsDivider: false
                    )
                }
                .buttonStyle(.plain)
                .brandCard()
                DSSectionTitle(WatchFaceLayoutText.section)
                    .padding(.top, DSSpacing.sectionTop - 10)
                    .padding(.horizontal, DSSpacing.s1)
                WatchFaceLayoutCard()
                Text(WatchFaceLayoutText.note).font(.footnote).foregroundStyle(BrandColors.dim)
                    .padding(.horizontal, DSSpacing.s1)
            }
        }
        .sheet(item: $sheet, onDismiss: { revision += 1 }) { TrainerPlanSheetContent(sheet: $0) }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
