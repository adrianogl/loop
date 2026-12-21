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
    let timeline: [Int64: RunRecords]
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    private typealias T = TrainerWeekBoardText

    init(group: TrainerWeekGroup, currentDay: Day, difficulty: TrainerWeekDifficulty? = nil, timeline: [Int64: RunRecords]) {
        self.group = group
        self.currentDay = currentDay
        self.difficulty = difficulty
        self.timeline = timeline
        let from = Self.date(group.start)
        let to = Self.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: timeline, races: raceIndex(raceRecords, withStrategies: false))
        let items = TrainerWeekItems.items(rows: group.rows, done: done)
        VStack(alignment: .leading, spacing: 0) {
            DSLaneGroup(title: group.title) {
                ForEach(items) { item($0) }
            }
            ForEach(group.rows) { row in restoreLine(row) }
            footer(doneKilometers: done.filter { !$0.isStrength }.compactMap(\.kilometers).reduce(0, +))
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
        let isToday = row.workout.day == currentDay
        let status = T.status(row, today: currentDay)
        let meters = runs.isEmpty ? (row.run?.meters ?? row.workout.totalMeters) : runs.compactMap(\.kilometers).reduce(0, +) * TrainerConstants.metersPerKilometer
        return HStack(alignment: .center, spacing: TrainerWeekBoardConstants.spacing) {
            Text(TrainerText.weekdayShort(row.workout.day))
                .font(.subheadline.weight(isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? BrandColors.accent : BrandColors.dim)
                .frame(width: TrainerWeekBoardConstants.dayWidth, alignment: .leading)
            DSIntensityTick(intensity: row.workout.kind == .off ? nil : intensity(row))
            typeDots(run: row.workout.kind != .off && row.hosted == nil, strength: !row.strength.isEmpty)
            T.title(row)
                .font(.subheadline)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if row.workout.kind != .off, row.hosted == nil, status?.hidesDistance != true {
                Text(TrainerText.kilometersNumber(meters))
                    .font(BrandFonts.number(DSLaneConstants.valueSize))
                    .foregroundStyle(BrandColors.text)
            }
            if let status {
                Text(status.text)
                    .font(status.isSymbol ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
                    .foregroundStyle(T.color(status.tone))
                    .frame(minWidth: TrainerWeekBoardConstants.statusWidth, alignment: .trailing)
            }
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .frame(minHeight: TrainerWeekBoardConstants.rowHeight)
        .background(row.isChanged ? BrandColors.track : Color.clear)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func extraLane(_ run: WorkoutRowData) -> some View {
        HStack(spacing: TrainerWeekBoardConstants.spacing) {
            Text(Day(iso: run.dayIso).map(TrainerText.weekdayShort) ?? "")
                .font(.subheadline).foregroundStyle(BrandColors.dim)
                .frame(width: TrainerWeekBoardConstants.dayWidth, alignment: .leading)
            DSIntensityTick(intensity: nil)
            typeDots(run: !run.isStrength, strength: run.isStrength)
            Text(run.title).font(.subheadline).foregroundStyle(BrandColors.text).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let kilometers = run.kilometers {
                Text(TrainerText.kilometersNumber(kilometers * TrainerConstants.metersPerKilometer))
                    .font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
            }
            Text(T.doneMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                .frame(minWidth: TrainerWeekBoardConstants.statusWidth, alignment: .trailing)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .frame(minHeight: TrainerWeekBoardConstants.rowHeight)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func typeDots(run: Bool, strength: Bool) -> some View {
        VStack(spacing: TrainerWeekBoardConstants.typeDotSpacing) {
            if run { Circle().fill(BrandColors.fitness).frame(width: TrainerWeekBoardConstants.typeDot, height: TrainerWeekBoardConstants.typeDot) }
            if strength { Circle().fill(BrandColors.strength).frame(width: TrainerWeekBoardConstants.typeDot, height: TrainerWeekBoardConstants.typeDot) }
        }
        .frame(width: TrainerWeekBoardConstants.typeDot)
        .accessibilityHidden(true)
    }

    private func intensity(_ row: TrainerDayRow) -> TrainerIntensity? {
        difficulty?.days.first { $0.day == row.workout.day }?.intensity ?? T.fallbackIntensity(row.workout.kind)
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

    private func footer(doneKilometers: Double) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                if let difficulty {
                    Text(T.load(difficulty)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
                Spacer(minLength: DSSpacing.s2)
                if let volume = T.volume(doneKilometers: doneKilometers, planned: group.plannedKilometers) {
                    Text(volume).font(BrandFonts.number(TrainerWeekBoardConstants.volumeSize)).foregroundStyle(BrandColors.text)
                }
            }
            DSIntensityLegend()
        }
        .padding(.top, DSSpacing.s3)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
    }

    static func date(_ day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .distantPast
    }
}
