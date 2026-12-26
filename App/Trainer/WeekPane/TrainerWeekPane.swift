import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis

struct TrainerWeekPane: View {
    let start: Day
    @Binding var selected: TrainerRoute
    let onBack: (() -> Void)?
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    init(start: Day, selected: Binding<TrainerRoute>, onBack: (() -> Void)? = nil) {
        self.start = start
        self.onBack = onBack
        _selected = selected
        let from = TrainerWeekBoard.date(start)
        let to = TrainerWeekBoard.date(start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: [:], races: raceIndex(raceRecords, withStrategies: false))
        let group = app.trainer.weekGroups.first { $0.start == start }
        let rows = TrainerWeekPaneText.rows(
            TrainerWeekItems.items(rows: group?.rows ?? [], done: done), selected: selected, today: app.trainer.currentDay,
            difficulty: group.flatMap(app.trainer.weekDifficulty)
        )
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                TrainerWeekPaneHeader(
                    title: TrainerPlanPageText.weekHeadline(index: app.trainer.weekNumber(of: start)),
                    subtitle: TrainerPlanPageText.weekSubheadline(start), onBack: onBack
                )
                TrainerWeekPaneList(rows: rows) { selected = $0 }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
    }
}

struct TrainerWeekPaneHeader: View {
    let title: String
    let subtitle: String
    var onBack: (() -> Void)?

    private typealias C = TrainerWeekPaneConstants

    var body: some View {
        HStack(spacing: C.headerSpacing) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: C.backSymbol)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .frame(width: C.backSize, height: C.backSize)
                        .background(BrandColors.card, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(C.backLabel)
            }
            (Text(title).foregroundStyle(BrandColors.text) + Text(DSAnswerHeadlineConstants.separator + subtitle).foregroundStyle(BrandColors.dim))
                .font(BrandFonts.display(C.headlineSize))
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, minHeight: C.headerHeight, alignment: .leading)
    }
}

struct TrainerWeekPaneList: View {
    let rows: [TrainerWeekPaneRow]
    let onSelect: (TrainerRoute) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                Button { onSelect(row.route) } label: {
                    TrainerWeekLane(data: row.lane, style: .pane, isSelected: row.isSelected)
                }
                .buttonStyle(.cardLink)
            }
        }
    }
}
