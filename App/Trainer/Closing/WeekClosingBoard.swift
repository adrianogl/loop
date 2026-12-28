import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis

struct WeekClosingBoard: View {
    let closing: WeekClosing
    let start: Day
    let group: TrainerWeekGroup?
    let isWide: Bool
    let timeline: [Int64: RunRecords]
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    private typealias C = WeekClosingConstants
    private typealias T = WeekClosingText
    private var model: TrainerModel { app.trainer }
    private var next: Day { start.adding(days: WeeklyPublishConstants.daysPerWeek) }

    init(closing: WeekClosing, start: Day, group: TrainerWeekGroup?, isWide: Bool, timeline: [Int64: RunRecords]) {
        self.closing = closing
        self.start = start
        self.group = group
        self.isWide = isWide
        self.timeline = timeline
        let from = TrainerWeekBoard.date(start)
        let to = TrainerWeekBoard.date(start.adding(days: WeeklyPublishConstants.daysPerWeek))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let done = WorkoutListModel.rows(records: records, timeline: timeline, races: raceIndex(raceRecords, withStrategies: false))
        let rows = WeekClosingRowsBuilder.rows(closing, group: group, done: done, today: model.currentDay)
        VStack(alignment: .leading, spacing: DSSpacing.s6) {
            DSAnswerHeadline(primary: T.headline(closing), secondary: T.volume(closing) + T.period)
            if isWide {
                columns {
                    summary
                    analysis
                } trailing: {
                    workouts(rows)
                }
            } else {
                summary
                workouts(rows)
                analysis
            }
            if start == model.lastClosedStart { nextWeek } else { nextLink }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            WeekClosingSummary(closing: closing)
            ClosedWeekTextView(start: start)
        }
    }

    @ViewBuilder
    private var analysis: some View {
        let partial = model.cyclePartial(start)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(T.analysis)
            WeekClosingAnalysis(sections: T.analysis(closing.payload.analysis, partial: partial))
        }
        if let partial { TrainerCyclePartialSection(partial: partial) }
    }

    @ViewBuilder
    private func workouts(_ rows: WeekClosingRows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WeekClosingRunSection(rows: rows.runs)
            ForEach(group?.rows ?? []) { TrainerWeekRestoreLine(row: $0) }
        }
        WeekClosingStrengthSection(rows: rows.strength)
        if !rows.extras.isEmpty {
            DSLaneGroup(title: T.extraSection, first: true) {
                ForEach(rows.extras) { run in
                    NavigationLink(value: TrainerRoute.workout(run.activityId)) {
                        TrainerWeekLane(data: TrainerWeekBoardText.extraLane(run, today: model.currentDay))
                    }
                    .buttonStyle(.cardLink)
                }
            }
        }
    }

    @ViewBuilder
    private var nextWeek: some View {
        if T.hasNext(closing) {
            let title = T.nextTitle(closing, start: next)
            let content = closing.payload.next
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                WeekClosingNextHeadline(closing: closing, title: title)
                if isWide {
                    columns {
                        WeekClosingNextRuns(next: content, title: title, route: route)
                    } trailing: {
                        WeekClosingNextStrength(next: content, watch: closing.payload.watch, title: title)
                    }
                } else {
                    WeekClosingNextRuns(next: content, title: title, route: route)
                    WeekClosingNextStrength(next: content, watch: closing.payload.watch, title: title)
                }
            }
        }
    }

    @ViewBuilder
    private var nextLink: some View {
        let following = app.weekClosings.week(next)
        if model.weekGroups.contains(where: { $0.start == next }) || following != nil {
            DSLaneGroup {
                NavigationLink(value: TrainerRoute.week(next.iso)) {
                    DSLane(title: T.nextWeek, value: T.weekTitle(following?.number ?? closing.nextNumber, start: next), style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
    }

    private func route(_ iso: String) -> TrainerRoute? {
        model.visibleRow(for: iso).map { .day($0.id) }
    }

    private func columns(@ViewBuilder _ leading: () -> some View, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .top, spacing: C.columnSpacing) {
            VStack(alignment: .leading, spacing: DSSpacing.s6) { leading() }.frame(maxWidth: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: DSSpacing.s6) { trailing() }.frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}
