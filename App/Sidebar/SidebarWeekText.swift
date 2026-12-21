import Insights
import LoopCore

enum SidebarWeekText {
    @MainActor static func summary(_ trainer: TrainerModel) -> SidebarWeekSummary? {
        let today = trainer.currentDay
        guard trainer.hasActivePlan else { return nil }
        let rows = trainer.activeWorkouts
            .filter { $0.day.weekStart == today.weekStart && $0.kind != .off }
            .compactMap { trainer.row(for: $0.id) }
        guard !rows.isEmpty else { return nil }
        let next = trainer.upNext.map { upNext in
            let title = TrainerUpNextText.headline(trainer.dayLine(upNext.next), showsDetail: false).title
            return title + TrainerText.otherDaySeparator + TrainerUpNextText.relativeDay(upNext.next.workout.day, today: today)
        }
        return SidebarWeekSummary(
            doneMeters: rows.compactMap(\.run?.meters).reduce(0, +), plannedMeters: rows.map(\.workout.totalMeters).reduce(0, +),
            doneWorkouts: rows.filter { SidebarConstants.doneKinds.contains($0.status) }.count, plannedWorkouts: rows.count,
            next: next
        )
    }

    static func kilometers(_ summary: SidebarWeekSummary) -> String {
        "\(whole(summary.doneMeters)) de \(whole(summary.plannedMeters)) km"
    }

    static func workouts(_ summary: SidebarWeekSummary) -> String {
        "\(summary.doneWorkouts) de \(summary.plannedWorkouts) treinos"
    }

    private static func whole(_ meters: Double) -> Int {
        Int((meters / 1000).rounded())
    }
}
