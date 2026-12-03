import Insights
import Storage
import SwiftData
import SwiftUI
import TrainingCore

struct TrainerWeekRows: View {
    let group: TrainerWeekGroup
    let currentDay: Day
    var collapseBefore: Day?
    var nextId: String?
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query private var history: [ActivityRecord]
    @State private var recordTimeline = RecordTimelineCache()
    @State private var showsPast = false

    init(group: TrainerWeekGroup, currentDay: Day, collapseBefore: Day? = nil, nextId: String? = nil) {
        self.group = group
        self.currentDay = currentDay
        self.collapseBefore = collapseBefore
        self.nextId = nextId
        let from = Self.date(group.start)
        let to = Self.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let items = TrainerWeekItems.items(rows: group.rows, done: WorkoutListModel.rows(records: records, timeline: recordTimeline.timeline(records: history)))
        if let collapseBefore {
            let split = TrainerUpNextFinder.split(items, before: collapseBefore)
            if let summary = TrainerUpNextText.doneSummary(split.past) {
                pastLine(summary)
                if showsPast { ForEach(split.past) { item($0) } }
            }
            ForEach(split.upcoming) { item($0) }
        } else {
            ForEach(items) { item($0) }
        }
    }

    private func pastLine(_ summary: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: TrainerConstants.dayRowCorner, style: .continuous)
        return Button { withAnimation { showsPast.toggle() } } label: {
            HStack(spacing: 8) {
                Image(systemName: TrainerUpNextConstants.doneSymbol).font(.caption.weight(.bold)).foregroundStyle(BrandColors.accent)
                Text(summary).font(.subheadline).foregroundStyle(BrandColors.dim)
                Spacer(minLength: 6)
                Text(showsPast ? TrainerUpNextConstants.hideDone : TrainerUpNextConstants.showDone).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .padding(.horizontal, BrandConstants.cardPadding)
            .padding(.vertical, TrainerUpNextConstants.collapsedVerticalPadding)
            .background(BrandColors.card.opacity(TrainerUpNextConstants.collapsedOpacity), in: shape)
            .overlay { shape.strokeBorder(BrandColors.cardBorder, lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func item(_ item: TrainerWeekItem) -> some View {
        switch item {
        case .planned(let row):
            VStack(spacing: DSSpacing.s1) {
                NavigationLink(value: TrainerRoute.day(row.id)) {
                    TrainerDayRowView(row: row, isToday: row.workout.day == currentDay, isNext: row.id == nextId)
                }
                .buttonStyle(.cardLink)
                if case .moved = row.postponed, let postpone = app.trainer.restorableLong(week: row.workout.day) {
                    TrainerLongRestoreButton(postpone: postpone)
                }
                if case .movedTo = row.postponed, let move = app.trainer.undoableMove(on: row.workout.day) {
                    TrainerMoveUndoButton(move: move)
                }
            }
        case .plannedDone(let row, let done):
            TrainerPlannedDoneCard(row: row, done: done, newIds: app.newActivityIds)
        case .done(let row):
            NavigationLink(value: TrainerRoute.workout(row.activityId)) {
                WorkoutRow(row: row, isFromPlan: true, isNew: app.newActivityIds.contains(row.activityId))
            }
            .buttonStyle(.plain)
        }
    }

    static func date(_ day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}
