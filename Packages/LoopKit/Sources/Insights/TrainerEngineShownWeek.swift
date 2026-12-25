import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func showingMissedWorkouts(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerPlan {
        let doneDays = Set(history.runs.map(\.day))
        var result = plan
        for (week, original) in plan.weekOriginals {
            for (day, workout) in missedWorkouts(plan, week: week, original: original, doneDays: doneDays, today: today) {
                guard let index = result.workouts.firstIndex(where: { $0.day == day }) else { continue }
                result.workouts[index] = workout
                result.weeks = weeks(of: result, adding: workout.totalMeters, on: week)
            }
        }
        return result
    }

    public static func keepingWeekOriginal(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerPlan {
        let week = today.isoWeekStart
        let doneDays = Set(history.runs.map(\.day))
        guard plan.weekOriginals[week] == nil, !vacatedDays(plan, week: week, doneDays: doneDays, today: today).isEmpty,
              let original = weekOriginal(plan, week: week, history: history, today: today),
              !missedWorkouts(plan, week: week, original: original, doneDays: doneDays, today: today).isEmpty else { return plan }
        var result = plan
        result.weekOriginals[week] = original
        return result
    }

    private static func missedWorkouts(
        _ plan: TrainerPlan, week: Day, original: [TrainerWorkout], doneDays: Set<Day>, today: Day
    ) -> [Day: TrainerWorkout] {
        var vacated = vacatedDays(plan, week: week, doneDays: doneDays, today: today)
        var result: [Day: TrainerWorkout] = [:]
        func take(_ workout: TrainerWorkout) -> Bool {
            guard C.reorderMissedKinds.contains(workout.kind), vacated.remove(workout.day) != nil else { return false }
            result[workout.day] = workout
            return true
        }
        let elsewhere = removedWorkouts(original: original, current: weekWorkouts(plan, week: week)).filter { !take($0) }
        for removed in elsewhere {
            _ = original.first { $0.kind == removed.kind && vacated.contains($0.day) }.map(take)
        }
        return result
    }

    private static func vacatedDays(_ plan: TrainerPlan, week: Day, doneDays: Set<Day>, today: Day) -> Set<Day> {
        Set(weekWorkouts(plan, week: week).map { ($0.day, $0.kind) }.filter { day, kind in
            kind == .off && day < today && !doneDays.contains(day) && !plan.replacedDays.contains(day) && !wasVacatedInTime(plan, day: day)
        }.map(\.0))
    }

    private static func wasVacatedInTime(_ plan: TrainerPlan, day: Day) -> Bool {
        plan.versions.last { $0.changes.contains { $0.day == day } }.map { Day.today(now: $0.createdAt) <= day } ?? false
    }
}
