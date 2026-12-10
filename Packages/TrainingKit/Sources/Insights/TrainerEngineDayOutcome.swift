import TrainingCore

extension TrainerEngine {
    public static func dayOutcome(_ workout: TrainerWorkout, plan: TrainerPlan?, history: TrainerHistory, today: Day) -> TrainerDayOutcome {
        if let plan, let hosted = hostedWorkout(on: workout.day, plan: plan, history: history, today: today) {
            return TrainerDayOutcome(status: .skipped, run: nil, hosted: hosted)
        }
        let result = status(of: workout, history: history, today: today, plan: plan)
        return TrainerDayOutcome(status: result.status, run: result.run, hosted: nil)
    }

    public static func dayOutcomes(plan: TrainerPlan, history: TrainerHistory, today: Day) -> [String: TrainerDayOutcome] {
        let runsByWeek = Dictionary(grouping: history.runs) { $0.day.isoWeekStart }
        let workoutsByWeek = Dictionary(grouping: plan.workouts) { $0.day.isoWeekStart }
        var outcomes: [String: TrainerDayOutcome] = [:]
        for (week, workouts) in workoutsByWeek {
            var weekPlan = plan
            weekPlan.workouts = workouts
            var weekHistory = history
            weekHistory.runs = runsByWeek[week] ?? []
            for workout in workouts where outcomes[workout.id] == nil {
                outcomes[workout.id] = dayOutcome(workout, plan: weekPlan, history: weekHistory, today: today)
            }
        }
        return outcomes
    }
}
