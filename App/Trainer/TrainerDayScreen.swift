import GarminAPI
import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore

struct TrainerDayScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isInWeekSplit) private var isInWeekSplit
    let iso: String
    @Query private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]
    @State private var tab: TrainerDayTab
    @State private var activityId: Int64?
    @State private var actions: TrainerHeaderActions?

    init(iso: String, tab: TrainerDayTab = .planned, activityId: Int64? = nil) {
        self.iso = iso
        _tab = State(initialValue: tab)
        _activityId = State(initialValue: activityId)
        let day = Day(iso: iso)
        let from = day.map(TrainerWeekBoard.date) ?? .distantPast
        let to = day.map { TrainerWeekBoard.date($0.adding(days: 1)) } ?? .distantPast
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let row = app.trainer.visibleRow(for: iso)
        let state = TrainerDayTabs.state(hasPlan: row != nil, runs: runs, plannedRunId: row?.run?.activityId, requested: tab, activityId: activityId)
        VStack(spacing: 0) {
            header(state)
            content(state)
        }
        .background(BrandBackground())
        .onPreferenceChange(TrainerHeaderActionsKey.self) { actions = $0 }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(dateText)
    }

    private var runs: [TrainerDayRun] {
        let races = raceIndex(raceRecords, withStrategies: false)
        return records
            .filter { ActivityTypeKey.isRun($0.typeKey) }
            .map { WorkoutListModel.row($0, races: races) }
            .filter { $0.dayIso == iso }
            .map(TrainerDayTabs.run)
    }

    @ViewBuilder
    private func content(_ state: TrainerDayTabState) -> some View {
        switch state.tab {
        case .planned:
            TrainerDayView(iso: iso, onShowDone: { id in
                activityId = id
                tab = .done
            })
        case .done:
            if let id = state.activityId {
                WorkoutDetailView(activityId: id, onShowPlanned: state.plannedEnabled ? { tab = .planned } : nil)
                    .id(id)
            } else {
                Spacer()
            }
        }
    }

    private var dateText: String {
        Day(iso: iso).map(TrainerText.longDate) ?? ""
    }

    private func tabs(_ state: TrainerDayTabState, neutral: Bool = false) -> some View {
        DSSegmentBar(
            options: [
                DSSegmentOption(value: TrainerDayTab.planned, title: TrainerDayScreenText.plannedTab, isEnabled: state.plannedEnabled),
                DSSegmentOption(value: TrainerDayTab.done, title: TrainerDayScreenText.doneTab, isEnabled: state.doneEnabled),
            ],
            selection: Binding(get: { state.tab }, set: { tab = $0 }), neutral: neutral
        )
    }

    private func header(_ state: TrainerDayTabState) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s4) {
                if isInWeekSplit {
                    Text(dateText).font(.subheadline).foregroundStyle(BrandColors.dim)
                    Spacer(minLength: 0)
                    if state.plannedEnabled && state.doneEnabled {
                        tabs(state, neutral: true).frame(width: TrainerDayScreenConstants.splitTabsWidth)
                    }
                    if state.tab == .done { actions?.view }
                } else {
                    tabs(state).frame(maxWidth: sizeClass == .regular ? TrainerDayScreenConstants.tabsMaximumWidth : .infinity)
                }
            }
            .frame(minHeight: isInWeekSplit ? TrainerWeekPaneConstants.headerHeight : nil)
            if state.showsRunPicker {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: TrainerDayScreenConstants.runChipSpacing) {
                        ForEach(state.runs) { run in
                            DSFilterChip(title: run.label, isSelected: run.activityId == state.activityId) {
                                activityId = run.activityId
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, DSSpacing.s2)
        .padding(.bottom, DSSpacing.s1)
    }
}
