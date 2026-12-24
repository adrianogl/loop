import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis

struct TrainerWeekPane: View {
    let start: Day
    @Binding var selected: TrainerRoute
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    private typealias C = TrainerWeekPaneConstants

    init(start: Day, selected: Binding<TrainerRoute>) {
        self.start = start
        _selected = selected
        let from = TrainerWeekBoard.date(start)
        let to = TrainerWeekBoard.date(start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: [:], races: raceIndex(raceRecords, withStrategies: false))
        let plan = app.trainer.weekGroups.first { $0.start == start }?.rows ?? []
        let rows = TrainerWeekItems.items(rows: plan, done: done).map { TrainerWeekPaneText.row($0, selected: selected, today: app.trainer.currentDay) }
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSAnswerHeadline(
                    primary: TrainerPlanPageText.weekHeadline(index: app.trainer.weekNumber(of: start)),
                    secondary: TrainerPlanPageText.weekSubheadline(start), level: .subpage
                )
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        Button { selected = row.route } label: {
                            label(row, hidesLine: row.isSelected || (index > 0 && rows[index - 1].isSelected))
                        }
                        .buttonStyle(.cardLink)
                        .accessibilityAddTraits(row.isSelected ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s4)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
    }

    private func label(_ row: TrainerWeekPaneRow, hidesLine: Bool) -> some View {
        HStack(spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: 0) {
                Text(row.day).font(.footnote).foregroundStyle(BrandColors.dim)
                row.title.font(.body).foregroundStyle(BrandColors.text).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let distance = row.distance {
                Text(distance).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize()
            }
            if let score = row.score {
                Text("\(score)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ScoreBadge.textColor(for: score))
                    .frame(minWidth: C.scoreMinimumWidth, alignment: .trailing)
                    .accessibilityLabel(String(format: C.scoreAccessibilityFormat, score))
            } else if let status = row.status {
                Text(status.text).font(.caption.weight(.semibold)).foregroundStyle(TrainerWeekBoardText.color(status.tone)).fixedSize()
            }
        }
        .monospacedDigit()
        .padding(.vertical, DSSpacing.s2)
        .frame(minHeight: DSFoldConstants.rowHeight)
        .background {
            if row.isSelected {
                RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous).fill(BrandColors.track).padding(.horizontal, -C.selectionOutset)
            }
        }
        .overlay(alignment: .top) {
            if !hidesLine { Rectangle().fill(BrandColors.line).frame(height: 1) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
