import Insights
import TrainingCore

enum TrainerUpNextFinder {
    static func find(rows: [TrainerDayRow], today: Day) -> TrainerUpNext? {
        let pending = rows
            .filter { $0.workout.day >= today && $0.workout.kind != .off && isPending($0.status) }
            .sorted { $0.workout.day < $1.workout.day }
        guard let next = pending.first else { return nil }
        return TrainerUpNext(next: next, following: pending.dropFirst().first)
    }

    static func split(_ items: [TrainerWeekItem], before day: Day) -> TrainerWeekSplit {
        TrainerWeekSplit(
            past: items.filter { $0.dayIso < day.iso },
            upcoming: items.filter { $0.dayIso >= day.iso }
        )
    }

    static func collapseDay(upNext: TrainerUpNext?, today: Day) -> Day {
        upNext?.next.workout.day ?? today.adding(days: 1)
    }

    private static func isPending(_ status: TrainerDayStatus) -> Bool {
        status == .planned || status == .today
    }
}
