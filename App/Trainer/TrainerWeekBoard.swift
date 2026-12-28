import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerWeekBoard: View {
    let group: TrainerWeekGroup
    let currentDay: Day
    var difficulty: TrainerWeekDifficulty?
    var showsTitle: Bool
    var selected: TrainerRoute?
    let timeline: [Int64: RunRecords]
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    init(group: TrainerWeekGroup, currentDay: Day, difficulty: TrainerWeekDifficulty? = nil, showsTitle: Bool = true, selected: TrainerRoute? = nil, timeline: [Int64: RunRecords]) {
        self.group = group
        self.currentDay = currentDay
        self.difficulty = difficulty
        self.showsTitle = showsTitle
        self.selected = selected
        self.timeline = timeline
        let from = Self.date(group.start)
        let to = Self.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: timeline, races: raceIndex(raceRecords, withStrategies: false))
        let entries = TrainerWeekEntries.entries(rows: group.rows, done: done)
        let rows = TrainerWeekPaneText.rows(
            entries, selected: selected, today: currentDay, difficulty: difficulty, previews: app.trainer.strengthPreviews(entries.compactMap(\.strength))
        )
        VStack(alignment: .leading, spacing: 0) {
            if showsTitle {
                DSSectionTitle(group.title).padding(.bottom, DSLaneConstants.groupLabelBottom)
            }
            TrainerWeekLoadBlock(data: TrainerWeekLoadText.block(
                difficulty: difficulty,
                doneKilometers: done.filter { !$0.isStrength }.compactMap(\.kilometers).reduce(0, +),
                plannedKilometers: group.plannedKilometers,
                showsAverage: group.start >= currentDay.weekStart
            ))
            if group.start <= app.closedWeekStart { ClosedWeekTextView(start: group.start) }
            DSLaneGroup(hidesBottomLine: rows.last?.isHighlighted == true) {
                ForEach(rows) { row in
                    TrainerRouteLink(route: row.route) { lane(row) }
                }
            }
            ForEach(group.rows) { TrainerWeekRestoreLine(row: $0) }
        }
    }

    @ViewBuilder
    private func lane(_ row: TrainerWeekPaneRow) -> some View {
        switch row.content {
        case .workout(let data): TrainerWeekLane(data: data, isSelected: row.isSelected)
        case .strength(let data): TrainerWeekStrengthLane(data: data, isSelected: row.isSelected)
        }
    }

    static func date(_ day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}

struct TrainerWeekRestoreLine: View {
    let row: TrainerDayRow
    @Environment(AppModel.self) private var app

    var body: some View {
        if case .moved = row.postponed, let postpone = app.trainer.restorableLong(week: row.workout.day) {
            TrainerLongRestoreButton(postpone: postpone)
        }
        if case .movedTo(let move) = row.postponed, let undo = app.trainer.undoableMove(on: row.workout.day) {
            TrainerMoveUndoButton(move: undo, caption: TrainerWeekBoardText.moved(move, workout: row.workout))
        }
    }
}
