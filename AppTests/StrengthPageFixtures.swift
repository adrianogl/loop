import Foundation
import GarminAPI
import Insights
import LoopCore
import MFIT
@testable import loop

enum StrengthPageFixtures {
    static let day = Day(iso: "2026-01-05")!

    static func exercise(_ name: String, _ category: String, reps: Int? = nil, seconds: Double? = nil, weight: Double? = nil, detail: String? = nil) -> StrengthExercise {
        StrengthExercise(
            name: name, detail: detail ?? reps.map { "\($0) rep" } ?? seconds.map { "\(Int($0)) segundos" }, category: category, exerciseKey: nil, reps: reps,
            seconds: seconds, weight: weight
        )
    }

    static let blocks = [
        StrengthBlock(exercises: [exercise("Agachamento livre", "SQUAT", reps: 8, weight: 60)], sets: 4, restSeconds: 90),
        StrengthBlock(exercises: [exercise("Terra romeno", "DEADLIFT", reps: 10, weight: 50)], sets: 3, restSeconds: 90),
        StrengthBlock(exercises: [
            exercise("Cadeira extensora", "LEG_EXTENSION", reps: 12, weight: 35), exercise("Mesa flexora", "LEG_CURL", reps: 12, weight: 30),
        ], sets: 3, restSeconds: 60),
        StrengthBlock(exercises: [exercise("Panturrilha em pé", "CALF_RAISE", reps: 15, weight: 40)], sets: 3, restSeconds: 60),
        StrengthBlock(exercises: [exercise("Prancha", "PLANK", seconds: 40)], sets: 2, restSeconds: 45),
    ]

    static let workout = StrengthWorkout(id: 7, day: day.iso, title: "Treino B · inferiores", blocks: blocks)

    static let garminSets: [StrengthSet] = {
        let squat = [60, 60, 62.5, 62.5].map { StrengthSet(category: "SQUAT", exerciseKey: nil, reps: 8, weight: $0, seconds: 30) }
        let hinge = [10, 10, 8].map { StrengthSet(category: "DEADLIFT", exerciseKey: nil, reps: $0, weight: 50, seconds: 30) }
        let pair = (0..<3).flatMap { _ in
            [StrengthSet(category: "LEG_EXTENSION", exerciseKey: nil, reps: 12, weight: 35), StrengthSet(category: "LEG_CURL", exerciseKey: nil, reps: 12, weight: 30)]
        }
        let calf = (0..<3).map { _ in StrengthSet(category: "CALF_RAISE", exerciseKey: nil, reps: 15, weight: 40) }
        let plank = (0..<2).map { _ in StrengthSet(category: "PLANK", exerciseKey: nil, reps: nil, weight: nil, seconds: 40) }
        return squat + hinge + pair + calf + plank
    }()

    static let session = StrengthSession(id: 900, day: day, title: workout.title, minutes: 41, averageHR: 112, maxHR: 148, workoutId: 7, effort: 6)
    static let previousBest = ["b1e1": 60.0, "b2e1": 50]

    @MainActor static func record(_ sets: [StrengthSet] = garminSets) -> StrengthSetsRecord? {
        StrengthSetsModel.record(sets, activityId: session.id, plan: StrengthPageBuilder.plan(workout), blocks: blocks)
    }

    static let generated = GeneratedStrengthWorkout(
        weekday: 1, group: .lower, intensity: .moderate, minutes: 30, place: .gym,
        exercises: [
            generatedExercise("SQUAT/BARBELL_BACK_SQUAT", "Agachamento livre", "SQUAT", 4, 8, rest: 90, weight: 60),
            generatedExercise("DEADLIFT/ROMANIAN_DEADLIFT", "Levantamento terra romeno", "DEADLIFT", 3, 10, rest: 90, weight: 50),
            generatedExercise("LEG_CURL/LEG_CURL", "Mesa flexora", "LEG_CURL", 3, 12, rest: 60, weight: 30, replaced: "Ponte de glúteo unilateral"),
            generatedExercise("CALF_RAISE/STANDING_CALF_RAISE", "Panturrilha em pé na máquina", "CALF_RAISE", 3, 15, rest: 60, weight: 40),
            GeneratedExercise(
                exerciseId: "PLANK/PLANK", name: "Prancha reta", category: "PLANK", exerciseName: "PLANK", sets: 2, reps: nil, seconds: 40, restSeconds: 45,
                weight: nil, perSide: false
            ),
        ],
        adjustments: [.qualityDay(original: .lower)]
    )

    private static func generatedExercise(
        _ id: String, _ name: String, _ category: String, _ sets: Int, _ reps: Int, rest: Int, weight: Double, replaced: String? = nil
    ) -> GeneratedExercise {
        GeneratedExercise(
            exerciseId: id, name: name, category: category, exerciseName: nil, sets: sets, reps: reps, seconds: nil, restSeconds: rest, weight: weight,
            perSide: false, replacedName: replaced
        )
    }
}
