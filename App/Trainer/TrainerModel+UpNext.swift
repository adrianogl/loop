import Insights
import LoopCore

extension TrainerModel {
    var upNext: TrainerUpNext? {
        guard hasActivePlan else { return nil }
        let today = currentDay
        let rows = visibleWorkouts
            .filter { $0.day >= today && $0.kind != .off }
            .sorted { $0.day < $1.day }
            .prefix(TrainerUpNextConstants.lookahead)
            .compactMap { row(for: $0.id) }
        return TrainerUpNextFinder.find(rows: rows, today: today)
    }
}
