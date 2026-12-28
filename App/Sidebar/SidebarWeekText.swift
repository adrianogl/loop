import Insights
import LoopCore

enum SidebarWeekText {
    private typealias C = SidebarConstants

    @MainActor static func summary(_ trainer: TrainerModel) -> SidebarWeekSummary? {
        let today = trainer.currentDay
        guard trainer.hasActivePlan else { return nil }
        let rows = trainer.activeWorkouts
            .filter { $0.day.weekStart == today.weekStart && $0.kind != .off }
            .compactMap { trainer.row(for: $0.id) }
        guard !rows.isEmpty else { return nil }
        return SidebarWeekSummary(
            doneMeters: rows.compactMap(\.run?.meters).reduce(0, +), plannedMeters: rows.map(\.workout.totalMeters).reduce(0, +),
            doneWorkouts: rows.filter { C.doneKinds.contains($0.status) }.count, plannedWorkouts: rows.count,
            bars: TodayWeekBars.make(days(rows, start: today.weekStart, today: today), strength: trainer.weekStrength(from: today.weekStart), today: today),
            next: trainer.upNext.map { next($0.next.workout, today: today) }
        )
    }

    static func days(_ rows: [TrainerDayRow], start: Day, today: Day) -> [WeeklyDay] {
        let runs = rows.compactMap(\.run).map { run in
            ReportRun(title: "", kilometers: run.meters / WorkoutConstants.metersPerKilometer, score: nil, day: run.day.iso)
        }
        return WeeklyReportBuilder.report(
            start: start, isCurrent: true, runs: runs, plannedKm: nil, race: nil, sessions: PlannedSessions.merge(garmin: [], trainer: rows.map(\.workout)), today: today
        ).days
    }

    static func next(_ workout: TrainerWorkout, today: Day) -> String {
        let when = TrainerUpNextText.relativeDay(workout.day, today: today)
        return String(
            format: C.nextFormat, when.prefix(1).uppercased() + when.dropFirst(), TrainerText.dayName(workout), TrainerText.distance(workout.totalMeters)
        )
    }

    static func workouts(_ summary: SidebarWeekSummary) -> String {
        String(format: C.workoutsFormat, summary.doneWorkouts, summary.plannedWorkouts)
    }
}
