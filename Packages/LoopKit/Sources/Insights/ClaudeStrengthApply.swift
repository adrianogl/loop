public enum ClaudeStrengthApply {
    public static func apply(_ imported: GeneratedStrengthWorkout, session: TrainerStrengthSession, context: StrengthContext) -> GeneratedStrengthWorkout {
        let fallback = StrengthGenerator.workout(for: session, context: context)
        let overriding = fallback.adjustments.contains { adjustment in
            switch adjustment {
            case .raceRest, .raceWeek, .lowReadiness: true
            default: false
            }
        }
        if overriding { return fallback }
        var result = imported
        if session.source == .trainer {
            result.exercises = result.exercises.map { loaded($0, context: context) }
        }
        if context.isRecoveryWeek {
            result.exercises = result.exercises.map(reduced)
            result.minutes = Int((Double(result.minutes) * StrengthGeneratorConstants.recoveryShare).rounded())
            result.adjustments.append(.recoveryWeek)
        }
        guard !context.pain.isEmpty else { return result }
        result.exercises.removeAll { StrengthCatalog.exercise($0.exerciseId)?.loads.isDisjoint(with: context.pain) == false }
        if result.exercises.count != imported.exercises.count {
            result.adjustments.append(.pain(context.pain))
        }
        return result
    }

    private static func reduced(_ exercise: GeneratedExercise) -> GeneratedExercise {
        var result = exercise
        result.sets = StrengthGenerator.recoverySets(exercise.sets)
        return result
    }

    private static func loaded(_ exercise: GeneratedExercise, context: StrengthContext) -> GeneratedExercise {
        guard exercise.weight == nil, let catalog = StrengthCatalog.exercise(exercise.exerciseId), catalog.takesLoad,
              let load = StrengthGenerator.load(for: catalog, reps: exercise.reps, context: context) else { return exercise }
        var result = exercise
        result.weight = load.weight
        result.suggestedLoad = load.suggestion
        return result
    }
}
