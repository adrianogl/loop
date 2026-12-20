import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerWeekRows: View {
    let group: TrainerWeekGroup
    let currentDay: Day
    var collapseBefore: Day?
    var nextId: String?
    var difficulty: TrainerWeekDifficulty?
    let timeline: [Int64: RunRecords]
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @State private var showsPast = false

    init(group: TrainerWeekGroup, currentDay: Day, collapseBefore: Day? = nil, nextId: String? = nil, difficulty: TrainerWeekDifficulty? = nil, timeline: [Int64: RunRecords]) {
        self.group = group
        self.currentDay = currentDay
        self.collapseBefore = collapseBefore
        self.nextId = nextId
        self.difficulty = difficulty
        self.timeline = timeline
        let from = Self.date(group.start)
        let to = Self.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let items = TrainerWeekItems.items(rows: group.rows, done: WorkoutListModel.rows(records: records, timeline: timeline))
        if let collapseBefore {
            let split = TrainerUpNextFinder.split(items, before: collapseBefore)
            let summary = TrainerUpNextText.doneSummary(split.past)
            weekCard(summary: summary)
            if summary != nil, showsPast { ForEach(split.past) { item($0) } }
            ForEach(split.upcoming) { item($0) }
        } else {
            weekCard(summary: nil)
            ForEach(items) { item($0) }
        }
    }

    @ViewBuilder
    private func weekCard(summary: String?) -> some View {
        if difficulty != nil || summary != nil {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if let difficulty {
                    TrainerWeekLoadLine(week: difficulty)
                    TrainerWeekDifficultyChart(week: difficulty)
                }
                if let summary {
                    if difficulty != nil { Divider().overlay(BrandColors.line) }
                    pastLine(summary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        }
    }

    private func pastLine(_ summary: String) -> some View {
        Button { withAnimation { showsPast.toggle() } } label: {
            HStack(spacing: DSSpacing.s2) {
                Image(systemName: TrainerUpNextConstants.doneSymbol).font(.caption.weight(.bold)).foregroundStyle(BrandColors.ready)
                Text(summary).font(.subheadline).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                Text(showsPast ? TrainerUpNextConstants.hideDone : TrainerUpNextConstants.showDone).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
            .contentShape(Rectangle())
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
