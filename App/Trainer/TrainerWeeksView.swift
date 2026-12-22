import Insights
import LoopCore
import WorkoutAnalysis
import Storage
import SwiftData
import SwiftUI

struct TrainerWeeksView: View {
    @Environment(AppModel.self) private var app

    private typealias T = TrainerPlanPageText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                TrainerPhaseProgress(cells: model.weekCells)
                DSLaneGroup(first: true) {
                    if let notice = model.nextWeekNotice {
                        DSLane(title: TrainerWeeksText.title(notice), detail: notice.release, dimmed: true)
                    }
                    ForEach(model.cycleCells) { cell in
                        if let start = cell.start, !cell.isPast || model.scoreboards.contains(where: { $0.start == start }) {
                            NavigationLink(value: TrainerRoute.week(start.iso)) { lane(cell) }
                                .buttonStyle(.cardLink)
                        } else {
                            lane(cell)
                        }
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s3)
        }
        .background(BrandBackground())
        .navigationTitle(T.cycleWeeks)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lane(_ cell: TrainerWeekCell) -> some View {
        let board = cell.start.flatMap { start in model.scoreboards.first { $0.start == start } }
        return DSLane(title: TrainerWeeksText.title(cell), detail: TrainerWeeksText.detail(cell, board: board), dimmed: cell.isPast) {
            HStack(spacing: DSSpacing.s2) {
                Text(cell.kilometers)
                    .font(BrandFonts.number(DSLaneConstants.valueSize))
                    .foregroundStyle(cell.isPast ? BrandColors.dim : BrandColors.text)
                if let status = TrainerWeeksText.status(cell, board: board) {
                    Text(status.text).font(.caption.weight(.semibold)).foregroundStyle(TrainerWeekBoardText.color(status.tone))
                        .frame(minWidth: TrainerWeeksConstants.statusWidth, alignment: .trailing)
                } else {
                    Color.clear.frame(width: TrainerWeeksConstants.statusWidth)
                }
            }
        }
    }
}

struct TrainerWeekPage: View {
    let iso: String
    @Environment(AppModel.self) private var app
    @State private var recordTimeline = RecordTimelineCache()
    @Query private var history: [ActivityRecord]
    @State private var adjust: TrainerAdjustEntry?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        let group = model.weekGroups.first { $0.start.iso == iso }
        let isHidden = Day(iso: iso).map { !model.isVisible($0) } ?? false
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let group {
                    TrainerWeekBoard(group: group, currentDay: model.currentDay, difficulty: model.weekDifficulty(group), timeline: recordTimeline.timeline(records: history))
                    if group.start >= model.visibleWindow.weekStart {
                        Button { adjust = TrainerAdjustEntry(day: group.start, chip: .lighterWeek) } label: {
                            Text(model.isLightWeek(group.start) ? TrainerText.unmarkLight : TrainerText.markLight)
                        }
                        .buttonStyle(.ds(.text))
                    }
                } else {
                    Text(isHidden ? TrainerVisibleWeekText.hiddenWeek : TrainerPlanPageText.weekNotFound).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s3)
        }
        .background(BrandBackground())
        .navigationTitle(group?.title ?? TrainerPlanPageText.cycleWeeks)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $adjust) { TrainerAdjustView(entry: $0) }
    }
}
