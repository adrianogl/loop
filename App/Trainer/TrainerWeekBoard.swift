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

    private typealias T = TrainerWeekBoardText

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
        let items = TrainerWeekItems.items(rows: group.rows, done: done)
        let lanes = T.hidingLinesAroundToday(items.map(lane))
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
            if let selected {
                let rows = TrainerWeekPaneText.rows(items, selected: selected, today: currentDay, difficulty: difficulty)
                DSLaneGroup(hidesBottomLine: rows.last?.isSelected == true) {
                    ForEach(rows) { row in
                        TrainerRouteLink(route: row.route) { TrainerWeekLane(data: row.lane, isSelected: row.isSelected) }
                    }
                }
            } else {
                DSLaneGroup(hidesBottomLine: lanes.last?.isToday == true) {
                    ForEach(Array(zip(items, lanes)), id: \.0.id) { item, lane in link(item, lane: lane) }
                }
            }
            ForEach(group.rows) { TrainerWeekRestoreLine(row: $0) }
        }
    }

    private func link(_ item: TrainerWeekItem, lane: TrainerWeekLaneData) -> some View {
        NavigationLink(value: route(item)) { TrainerWeekLane(data: lane) }
            .buttonStyle(.cardLink)
    }

    private func route(_ item: TrainerWeekItem) -> TrainerRoute {
        switch item {
        case .planned(let row), .plannedDone(let row, _): .day(row.id)
        case .done(let run): .workout(run.activityId)
        }
    }

    private func lane(_ item: TrainerWeekItem) -> TrainerWeekLaneData {
        switch item {
        case .planned(let row): T.lane(row, runs: [], today: currentDay, difficulty: difficulty)
        case .plannedDone(let row, let runs): T.lane(row, runs: runs, today: currentDay, difficulty: difficulty)
        case .done(let run): T.extraLane(run, today: currentDay)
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
