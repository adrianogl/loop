import Storage
import SwiftData
import SwiftUI
import LoopCore

struct TrainerWorkoutDestination: View {
    @Environment(AppModel.self) private var app
    let activityId: Int64
    @Query private var records: [ActivityRecord]

    init(activityId: Int64) {
        self.activityId = activityId
        _records = Query(filter: #Predicate<ActivityRecord> { $0.activityId == activityId })
    }

    var body: some View {
        if let record = records.first, case let iso = WorkoutListModel.row(record).dayIso,
           TrainerDayTabs.opensDay(isRun: ActivityTypeKey.isRun(record.typeKey), hasPlan: app.trainer.row(for: iso) != nil) {
            TrainerDayScreen(iso: iso, tab: .done, activityId: activityId)
        } else {
            WorkoutDetailView(activityId: activityId).environment(\.isInWeekSplit, false)
        }
    }
}
