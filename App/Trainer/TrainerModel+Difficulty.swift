import Foundation
import Insights
import LoopCore

extension TrainerModel {
    var difficultyReferences: TrainerDifficultyReferences {
        TrainerDifficulty.references(history: history, today: currentDay, weekStart: currentDay.weekStart)
    }

    func difficulty(for row: TrainerDayRow) -> TrainerWorkoutDifficulty? {
        guard row.workout.kind != .off else { return nil }
        return TrainerDifficulty.workout(
            row.workout, run: row.run, planWorkouts: plan?.workouts ?? [], references: difficultyReferences, fallback: easyPaceBand
        )
    }

    func weekDifficulty(_ group: TrainerWeekGroup) -> TrainerWeekDifficulty? {
        guard plan != nil else { return nil }
        return TrainerDifficulty.week(
            start: group.start, workouts: group.rows.map(\.workout),
            matchedRuns: Dictionary(group.rows.compactMap { row in row.run.map { (row.workout.day, $0) } }, uniquingKeysWith: { first, _ in first }),
            history: history, today: currentDay,
            references: difficultyReferences, fallback: easyPaceBand
        )
    }
}
