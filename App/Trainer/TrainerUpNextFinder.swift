import Insights
import LoopCore

enum TrainerUpNextFinder {
    static func find(rows: [TrainerDayRow], today: Day) -> TrainerUpNext? {
        let pending = rows
            .filter { $0.workout.day >= today && $0.workout.kind != .off && isPending($0.status) }
            .sorted { $0.workout.day < $1.workout.day }
        guard let next = pending.first else { return nil }
        return TrainerUpNext(next: next, following: pending.dropFirst().first)
    }

    private static func isPending(_ status: TrainerDayStatus) -> Bool {
        status == .planned || status == .today
    }
}
