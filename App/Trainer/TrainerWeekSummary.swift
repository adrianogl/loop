import Insights
import Storage
import SwiftData
import SwiftUI
import TrainingCore

struct TrainerWeekSummary: View {
    let group: TrainerWeekGroup
    @Query private var records: [ActivityRecord]

    init(group: TrainerWeekGroup) {
        self.group = group
        let from = TrainerWeekRows.date(group.start)
        let to = TrainerWeekRows.date(group.start.adding(days: 7))
        _records = Query(filter: #Predicate<ActivityRecord> { $0.start >= from && $0.start < to }, sort: \.start)
    }

    var body: some View {
        if let week = WorkoutListModel.week(start: group.start, records: records, plannedKilometers: group.plannedKilometers) {
            VStack(alignment: .leading, spacing: 6) {
                Text(WorkoutListModel.weekSummary(week))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                if let progress = week.plannedProgress {
                    DSProgressBar(value: progress, height: WorkoutConstants.weekBarHeight)
                }
            }
        }
    }
}
