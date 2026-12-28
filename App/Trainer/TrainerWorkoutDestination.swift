import Storage
import SwiftData
import SwiftUI
import LoopCore

struct TrainerWorkoutDestination: View {
    @Environment(AppModel.self) private var app
    let activityId: Int64
    @Environment(\.isInWeekSplit) private var isInWeekSplit
    @Query private var records: [ActivityRecord]
    @State private var actions: TrainerHeaderActions?

    init(activityId: Int64) {
        self.activityId = activityId
        _records = Query(filter: #Predicate<ActivityRecord> { $0.activityId == activityId })
    }

    var body: some View {
        if let record = records.first, case let iso = WorkoutListModel.row(record).dayIso,
           TrainerDayTabs.opensDay(isRun: ActivityTypeKey.isRun(record.typeKey), hasPlan: app.trainer.row(for: iso) != nil) {
            TrainerDayScreen(iso: iso, tab: .done, activityId: activityId)
        } else if let record = records.first, ActivityTypeKey.isStrength(record.typeKey), record.localDay != nil {
            VStack(spacing: 0) {
                if isInWeekSplit { TrainerPaneDate(text: date) { actions?.view } }
                StrengthActivityDetailView(activityId: activityId)
            }
            .background(BrandBackground())
            .onPreferenceChange(TrainerHeaderActionsKey.self) { actions = $0 }
        } else {
            VStack(spacing: 0) {
                if isInWeekSplit { TrainerPaneTitle(text: date) { actions?.view } }
                WorkoutDetailView(activityId: activityId)
            }
            .background(BrandBackground())
            .onPreferenceChange(TrainerHeaderActionsKey.self) { actions = $0 }
        }
    }

    private var date: String {
        records.first.flatMap { Day(iso: WorkoutListModel.row($0).dayIso) }.map(TrainerText.longDate) ?? ""
    }
}
