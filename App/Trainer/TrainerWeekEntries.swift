import LoopCore

enum TrainerWeekEntries {
    static func entries(rows: [TrainerDayRow], done: [WorkoutRowData]) -> [TrainerWeekEntry] {
        let workouts = TrainerWeekItems.items(rows: rows, done: done).filter { !$0.isStrength }
        let sessions = strength(rows: rows, done: done)
        let days = Set(workouts.map(\.dayIso)).union(sessions.map(\.dayIso)).sorted()
        return days.flatMap { day -> [TrainerWeekEntry] in
            let runs = workouts.filter { $0.dayIso == day }
            var lines = sessions.filter { $0.dayIso == day }
            if runs.isEmpty, !lines.isEmpty { lines[0].showsDate = true }
            return runs.map(TrainerWeekEntry.workout) + lines.map(TrainerWeekEntry.strength)
        }
    }

    static func route(_ strength: TrainerWeekStrength) -> TrainerRoute {
        if let activity = strength.activity { return .workout(activity.activityId) }
        guard let line = strength.line else { return .day(strength.dayIso) }
        return .strengthDay(strength.dayIso, line.id)
    }

    private static func strength(rows: [TrainerDayRow], done: [WorkoutRowData]) -> [TrainerWeekStrength] {
        let activities = done.filter(\.isStrength).reversed()
        var claimed: Set<Int64> = []
        let planned = rows.flatMap { row in
            row.strength.map { line in
                let activity = activities.first { $0.activityId == line.activityId && !claimed.contains($0.activityId) }
                if let activity { claimed.insert(activity.activityId) }
                return TrainerWeekStrength(dayIso: row.workout.day.iso, line: line, activity: activity)
            }
        }
        let extras = activities.filter { !claimed.contains($0.activityId) }.map { TrainerWeekStrength(dayIso: $0.dayIso, activity: $0) }
        return planned + extras
    }
}
