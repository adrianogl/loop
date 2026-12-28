import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis

struct TrainerWeekSplit<Leading: View>: View {
    let start: Day
    let width: CGFloat
    let closed: WeekClosingHeader?
    @Binding var chosen: TrainerRoute?
    @ViewBuilder let leading: (TrainerRoute?) -> Leading
    @Environment(AppModel.self) private var app
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]

    private typealias C = TrainerWeekPaneConstants

    init(
        start: Day, width: CGFloat, closed: WeekClosingHeader?, chosen: Binding<TrainerRoute?>, @ViewBuilder leading: @escaping (TrainerRoute?) -> Leading
    ) {
        self.start = start
        self.width = width
        self.closed = closed
        _chosen = chosen
        self.leading = leading
        let from = TrainerWeekBoard.date(start)
        let to = TrainerWeekBoard.date(start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let selected = selection
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) { leading(selected) }
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, DSSpacing.s2)
                    .padding(.bottom, DSSpacing.s6)
            }
            .environment(\.openTrainerRoute, TrainerRouteOpener { chosen = $0 })
            .frame(width: TrainerWeekSplitRule.paneWidth(width))
            Rectangle().fill(BrandColors.line).frame(width: C.dividerWidth).ignoresSafeArea(edges: .bottom)
            detail(selected)
                .id(selected)
                .environment(\.isInWeekSplit, true)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var selection: TrainerRoute? {
        let done = WorkoutListModel.rows(records: records, timeline: [:], races: raceIndex(raceRecords, withStrategies: false))
        let rows = app.trainer.weekGroups.first { $0.start == start }?.rows ?? []
        return TrainerWeekSplitRule.selection(
            chosen, items: TrainerWeekItems.items(rows: rows, done: done), today: app.trainer.currentDay, next: app.trainer.upNext?.next.id, closed: closed?.start
        )
    }

    @ViewBuilder
    private func detail(_ route: TrainerRoute?) -> some View {
        switch route {
        case .day(let iso): TrainerDayScreen(iso: iso)
        case .workout(let id): TrainerWorkoutDestination(activityId: id)
        case .week(let iso): TrainerWeekPage(iso: iso)
        default: BrandBackground()
        }
    }
}

struct TrainerPaneTitle<Trailing: View>: View {
    let text: String
    @ViewBuilder var trailing: Trailing

    private typealias C = TrainerWeekPaneConstants

    var body: some View {
        HStack(spacing: DSSpacing.s4) {
            Text(text)
                .font(BrandFonts.display(C.headlineSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
        }
        .frame(minHeight: C.headerHeight)
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, DSSpacing.s2)
    }
}
