import GarminAPI
import Insights
import Storage
import SwiftData
import SwiftUI
import TrainingCore

struct TrainerDayScreen: View {
    @Environment(AppModel.self) private var app
    let iso: String
    @Query private var records: [ActivityRecord]
    @State private var tab: TrainerDayTab
    @State private var activityId: Int64?

    init(iso: String, tab: TrainerDayTab = .planned, activityId: Int64? = nil) {
        self.iso = iso
        _tab = State(initialValue: tab)
        _activityId = State(initialValue: activityId)
        let day = Day(iso: iso)
        let from = day.map(TrainerWeekRows.date) ?? .distantPast
        let to = day.map { TrainerWeekRows.date($0.adding(days: 1)) } ?? .distantPast
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        let row = app.trainer.row(for: iso)
        let state = TrainerDayTabs.state(hasPlan: row != nil, runs: runs, plannedRunId: row?.run?.activityId, requested: tab, activityId: activityId)
        VStack(spacing: 0) {
            header(state)
            content(state)
        }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(Day(iso: iso).map(TrainerText.longDate) ?? "")
    }

    private var runs: [TrainerDayRun] {
        records
            .filter { ActivityTypeKey.isRun($0.typeKey) }
            .map(WorkoutListModel.row)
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

    private func header(_ state: TrainerDayTabState) -> some View {
        let C = TrainerDayScreenConstants.self
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: C.segmentSpacing) {
                segment(TrainerDayScreenText.plannedTab, value: .planned, state: state, enabled: state.plannedEnabled)
                segment(TrainerDayScreenText.doneTab, value: .done, state: state, enabled: state.doneEnabled)
            }
            .padding(C.trackPadding)
            .background(BrandColors.card, in: RoundedRectangle(cornerRadius: C.trackRadius, style: .continuous))
            if state.showsRunPicker {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: C.runChipSpacing) {
                        ForEach(state.runs) { run in
                            DSFilterChip(title: run.label, isSelected: run.activityId == state.activityId) {
                                activityId = run.activityId
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, DSSpacing.s2)
        .padding(.bottom, DSSpacing.s1)
    }

    private func segment(_ title: String, value: TrainerDayTab, state: TrainerDayTabState, enabled: Bool) -> some View {
        let C = TrainerDayScreenConstants.self
        let selected = state.tab == value
        return Button { tab = value } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? BrandColors.onAccent : BrandColors.text)
                .frame(maxWidth: .infinity, minHeight: C.segmentHeight)
                .background(selected ? BrandColors.accentFill : Color.clear, in: RoundedRectangle(cornerRadius: C.segmentRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : C.disabledOpacity)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
