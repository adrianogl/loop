import Insights
import LoopCore
import RemoteSync

extension TrainerModel {
    var watchNextRuns: [WatchNextRun] {
        guard hasActivePlan else { return [] }
        let today = currentDay
        return visibleWorkouts
            .filter { $0.day >= today && $0.kind != .off }
            .sorted { $0.day < $1.day }
            .compactMap { row(for: $0.id) }
            .filter { TrainerUpNextFinder.isPending($0.status) }
            .map { WatchNextRun(day: $0.workout.day.iso, title: "\(TrainerText.dayName($0.workout)) \(TrainerText.distance($0.workout.totalMeters))") }
    }
}
