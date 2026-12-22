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
    let timeline: [Int64: RunRecords]
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    private typealias T = TrainerWeekBoardText

    init(group: TrainerWeekGroup, currentDay: Day, difficulty: TrainerWeekDifficulty? = nil, showsTitle: Bool = true, timeline: [Int64: RunRecords]) {
        self.group = group
        self.currentDay = currentDay
        self.difficulty = difficulty
        self.showsTitle = showsTitle
        self.timeline = timeline
        let from = Self.date(group.start)
        let to = Self.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: timeline, races: raceIndex(raceRecords, withStrategies: false))
        let items = TrainerWeekItems.items(rows: group.rows, done: done)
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
            DSLaneGroup {
                ForEach(items) { item($0) }
            }
            ForEach(group.rows) { row in restoreLine(row) }
        }
    }

    @ViewBuilder
    private func item(_ item: TrainerWeekItem) -> some View {
        switch item {
        case .planned(let row):
            NavigationLink(value: TrainerRoute.day(row.id)) { lane(row, runs: []) }
                .buttonStyle(.cardLink)
        case .plannedDone(let row, let runs):
            NavigationLink(value: TrainerRoute.day(row.id)) { lane(row, runs: runs) }
                .buttonStyle(.cardLink)
        case .done(let run):
            NavigationLink(value: TrainerRoute.workout(run.activityId)) { extraLane(run) }
                .buttonStyle(.cardLink)
        }
    }

    private func lane(_ row: TrainerDayRow, runs: [WorkoutRowData]) -> some View {
        TrainerWeekLane(data: T.lane(row, runs: runs, today: currentDay, difficulty: difficulty))
    }

    private func extraLane(_ run: WorkoutRowData) -> some View {
        TrainerWeekLane(data: T.extraLane(run, today: currentDay))
    }

    @ViewBuilder
    private func restoreLine(_ row: TrainerDayRow) -> some View {
        if case .moved = row.postponed, let postpone = app.trainer.restorableLong(week: row.workout.day) {
            TrainerLongRestoreButton(postpone: postpone)
        }
        if case .movedTo(let move) = row.postponed, let undo = app.trainer.undoableMove(on: row.workout.day) {
            TrainerMoveUndoButton(move: undo, caption: T.moved(move))
        }
    }

    static func date(_ day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}
