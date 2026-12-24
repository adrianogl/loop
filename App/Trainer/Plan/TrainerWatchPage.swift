import SwiftUI

struct TrainerWatchPage: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?
    @State private var revision = 0

    private typealias T = TrainerPlanScreenText

    var body: some View {
        TrainerPlanPageFrame(title: WatchKindConstants.settingsTitle) {
            DSLaneGroup(title: T.watchGroup, first: true) {
                ForEach(WatchKind.allCases) { kind in
                    DSLaneCheck(title: kind.title, detail: kind.detail, checked: (app.watchKind ?? .garmin) == kind) {
                        app.chooseWatch(kind)
                    }
                }
            }
            Text(WatchKindConstants.settingsFooter).font(.footnote).foregroundStyle(BrandColors.dim)
            TrainerPlanWatchLanes { sheet = $0 }
                .id(revision)
            if app.watchKind?.usesGarmin != false {
                DSLaneGroup(title: T.onWatchGroup) {
                    NavigationLink(value: MorePage.watchToken) {
                        DSLane(title: MoreText.watchTokenRow, showsChevron: true) {
                            DSStateBadge(
                                tone: app.remoteSync.hasWatchToken ? .good : .neutral,
                                text: app.remoteSync.hasWatchToken ? RemoteSyncSettingsConstants.activeBadge : RemoteSyncSettingsConstants.noTokenBadge
                            )
                        }
                    }
                    .buttonStyle(.plain)
                    if app.remoteSync.isEnabled, app.remoteSync.hasWatchToken {
                        WatchCalendarRow()
                    }
                }
                DSLaneGroup(title: WatchFaceLayoutText.section) {
                    WatchFaceLayoutLanes()
                }
                Text(WatchFaceLayoutText.note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        .dsModal(item: $sheet, onDismiss: { revision += 1 }) { TrainerPlanSheetContent(sheet: $0) }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
