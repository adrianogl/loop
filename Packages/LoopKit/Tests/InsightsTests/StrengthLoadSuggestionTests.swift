import Testing
import LoopCore
@testable import Insights

@Suite struct StrengthLoadSuggestionTests {
    private func exercise(_ id: String) -> CatalogExercise {
        StrengthCatalog.exercise(id)!
    }

    private func record(_ weight: Double, day: String? = "2026-11-10", reps: Int? = 10) -> [StrengthLoadRecord] {
        [StrengthLoadRecord(weight: weight, completedAllSets: true, day: day, reps: reps)]
    }

    @Test func same_movement_from_another_category_never_suggests() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("HIP_RAISE/WEIGHTED_SINGLE_LEG_HIP_RAISE"), reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(40)]) == nil)
        #expect(StrengthLoadSuggestion.suggest(for: exercise("LEG_CURL/WEIGHTED_LEG_CURL"), reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(100)]) == nil)
    }

    @Test func compound_never_feeds_isolation() {
        for target in StrengthCatalog.all where target.isIsolation {
            let compounds = StrengthCatalog.all.filter { !$0.isIsolation && $0.category == target.category }
            let history = Dictionary(uniqueKeysWithValues: compounds.map { ($0.id, record(100)) })
            #expect(StrengthLoadSuggestion.suggest(for: target, reps: 10, history: history) == nil, "\(target.id)")
        }
    }

    @Test func advanced_and_timed_exercises_neither_give_nor_receive_a_suggestion() {
        for id in ["SQUAT/OVERHEAD_BARBELL_SQUAT", "SQUAT/ZERCHER_SQUAT", "SQUAT/THRUSTERS"] {
            #expect(StrengthLoadSuggestion.suggest(for: exercise(id), reps: 10, history: ["SQUAT/BARBELL_BACK_SQUAT": record(100)]) == nil, "\(id)")
            #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/BARBELL_BACK_SQUAT"), reps: 10, history: [id: record(40)]) == nil, "\(id)")
        }
        #expect(StrengthLoadSuggestion.suggest(for: exercise("BENCH_PRESS/ISOMETRIC_BARBELL_BENCH_PRESS"), reps: nil, history: ["BENCH_PRESS/BARBELL_BENCH_PRESS": record(60)]) == nil)
        #expect(StrengthLoadSuggestion.suggest(for: exercise("LEG_CURL/GOOD_MORNING"), reps: 10, history: ["LEG_CURL/WEIGHTED_LEG_CURL": record(40)]) == nil)
    }

    @Test func base_with_fewer_reps_never_suggests() {
        let target = exercise("SQUAT/BARBELL_FRONT_SQUAT")
        #expect(StrengthLoadSuggestion.suggest(for: target, reps: 12, history: ["SQUAT/BARBELL_BACK_SQUAT": record(100, reps: 6)]) == nil)
        #expect(StrengthLoadSuggestion.suggest(for: target, reps: 6, history: ["SQUAT/BARBELL_BACK_SQUAT": record(100, reps: 12)])?.weight == 80)
        #expect(StrengthLoadSuggestion.suggest(for: target, reps: 6, history: ["SQUAT/BARBELL_BACK_SQUAT": record(100, reps: nil)])?.weight == 80)
    }

    @Test func rdl_barbell_40_to_single_leg_rdl_dumbbell_is_8() {
        let suggestion = StrengthLoadSuggestion.suggest(for: exercise("DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL"), reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(40)])
        #expect(suggestion?.weight == 8)
        #expect(suggestion?.baseId == "DEADLIFT/ROMANIAN_DEADLIFT")
        #expect(suggestion?.baseWeight == 40)
    }

    @Test func unilateral_base_never_suggests_bilateral_across_category() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("DEADLIFT/ROMANIAN_DEADLIFT"), reps: 10, history: ["DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL": record(10)]) == nil)
    }

    @Test func same_equipment_bilateral_discount_only() {
        let suggestion = StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: ["SQUAT/GOBLET_SQUAT": record(16)])
        #expect(suggestion?.weight == 12)
    }

    @Test func rounds_down_to_increment() {
        let suggestion = StrengthLoadSuggestion.suggest(for: exercise("SQUAT/BARBELL_FRONT_SQUAT"), reps: 10, history: ["SQUAT/BARBELL_BACK_SQUAT": record(87)])
        #expect(suggestion?.weight == 67.5)
    }

    @Test func below_one_increment_returns_nil() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL"), reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(2)]) == nil)
    }

    @Test func bodyweight_never_suggests() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/AIR_SQUAT"), reps: 10, history: ["SQUAT/BARBELL_BACK_SQUAT": record(80)]) == nil)
    }

    @Test func no_same_pattern_history_returns_nil() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(60)]) == nil)
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: [:]) == nil)
    }

    @Test func same_equipment_wins_over_barbell_pair() {
        let history = ["SQUAT/BARBELL_BACK_SQUAT": record(100, day: "2026-11-15"), "SQUAT/GOBLET_SQUAT": record(16, day: "2026-11-01")]
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: history)?.baseId == "SQUAT/GOBLET_SQUAT")
    }

    @Test func most_recent_base_wins_and_ties_are_alphabetical() {
        let recent = ["SQUAT/GOBLET_SQUAT": record(16, day: "2026-11-01"), "SQUAT/WIDE_STANCE_GOBLET_SQUAT": record(20, day: "2026-11-12")]
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: recent)?.baseId == "SQUAT/WIDE_STANCE_GOBLET_SQUAT")
        let tie = ["SQUAT/WIDE_STANCE_GOBLET_SQUAT": record(20), "SQUAT/GOBLET_SQUAT": record(16)]
        #expect(StrengthLoadSuggestion.suggest(for: exercise("SQUAT/DUMBBELL_FRONT_SQUAT"), reps: 10, history: tie)?.baseId == "SQUAT/GOBLET_SQUAT")
    }

    @Test func unilateral_base_never_feeds_a_bilateral_target() {
        #expect(StrengthLoadSuggestion.suggest(for: exercise("DEADLIFT/DUMBBELL_STRAIGHT_LEG_DEADLIFT"), reps: 10, history: ["DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL": record(10)]) == nil)
    }

    @Test func existing_record_is_not_overridden() throws {
        let session = TrainerStrengthSession(weekday: 2, group: .lower, legLoad: .heavy, name: "x", source: .trainer, intensity: .heavy, minutes: 60, place: .gym)
        let target = try #require(StrengthGenerator.workout(for: session, context: StrengthContext()).exercises.first).exerciseId
        let loads = [target: [StrengthLoadRecord(weight: 40, completedAllSets: false, day: "2026-11-10")]]
        let workout = StrengthGenerator.workout(for: session, context: StrengthContext(loads: loads))
        let first = try #require(workout.exercises.first { $0.exerciseId == target })
        #expect(first.weight == 40)
        #expect(first.suggestedLoad == nil)
    }

    @Test func apply_suggests_for_claude_exercises_without_weight() {
        let session = TrainerStrengthSession(weekday: 2, group: .lower, legLoad: .heavy, name: "x", source: .trainer, intensity: .heavy, minutes: 45, place: .gym)
        let target = exercise("SQUAT/DUMBBELL_FRONT_SQUAT")
        func item(_ weight: Double?) -> GeneratedExercise {
            GeneratedExercise(exerciseId: target.id, name: target.name, category: target.category, exerciseName: target.exerciseName, sets: 3, reps: 10, seconds: nil, restSeconds: 90, weight: weight, perSide: false)
        }
        func workout(_ weight: Double?) -> GeneratedStrengthWorkout {
            GeneratedStrengthWorkout(weekday: 2, group: .lower, intensity: .heavy, minutes: 45, place: .gym, exercises: [item(weight)], adjustments: [])
        }
        let context = StrengthContext(loads: ["SQUAT/GOBLET_SQUAT": record(16)])
        let suggested = ClaudeStrengthApply.apply(workout(nil), session: session, context: context)
        #expect(suggested.exercises.first?.weight == 12)
        #expect(suggested.exercises.first?.suggestedLoad?.baseId == "SQUAT/GOBLET_SQUAT")
        let kept = ClaudeStrengthApply.apply(workout(20), session: session, context: context)
        #expect(kept.exercises.first?.weight == 20)
        #expect(kept.exercises.first?.suggestedLoad == nil)
    }

    @Test func mfit_workouts_untouched() {
        let session = TrainerStrengthSession(weekday: 2, group: .lower, legLoad: .heavy, name: "x", source: .mfit, intensity: .heavy, minutes: 45, place: .gym)
        let target = exercise("SQUAT/DUMBBELL_FRONT_SQUAT")
        let item = GeneratedExercise(exerciseId: target.id, name: target.name, category: target.category, exerciseName: target.exerciseName, sets: 3, reps: 10, seconds: nil, restSeconds: 90, weight: nil, perSide: false)
        let workout = GeneratedStrengthWorkout(weekday: 2, group: .lower, intensity: .heavy, minutes: 45, place: .gym, exercises: [item], adjustments: [])
        let result = ClaudeStrengthApply.apply(workout, session: session, context: StrengthContext(loads: ["SQUAT/GOBLET_SQUAT": record(16)]))
        #expect(result.exercises.first?.weight == nil)
        #expect(result.exercises.first?.suggestedLoad == nil)
    }

    @Test func per_hand_only_from_barbell_to_handheld() {
        let fromBarbell = SuggestedLoad(weight: 8, baseId: "DEADLIFT/ROMANIAN_DEADLIFT", baseWeight: 40, baseDay: nil)
        #expect(StrengthLoadSuggestion.isPerHand(fromBarbell, for: exercise("DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL")))
        #expect(!StrengthLoadSuggestion.isPerHand(fromBarbell, for: exercise("DEADLIFT/SINGLE_LEG_BARBELL_DEADLIFT")))
    }

    @Test func takes_load_follows_loaded_equipment() {
        #expect(exercise("SQUAT/GOBLET_SQUAT").takesLoad)
        #expect(!StrengthCatalog.all.filter { $0.equipment == .bodyweight }.contains { $0.takesLoad })
    }

    @Test func steps_match_suggested_weight_for_rdl_to_single_leg_dumbbell() throws {
        let target = exercise("DEADLIFT/SINGLE_LEG_ROMANIAN_DEADLIFT_WITH_DUMBBELL")
        let suggestion = try #require(StrengthLoadSuggestion.suggest(for: target, reps: 10, history: ["DEADLIFT/ROMANIAN_DEADLIFT": record(40)]))
        let steps = try #require(StrengthLoadSuggestion.steps(for: target, suggestion: suggestion))
        #expect(steps.map(\.kind) == [.unilateral, .perHand, .firstTime])
        #expect(steps.map(\.weight) == [20, 10, 8])
        #expect(steps.map(\.share) == [0.5, 0.5, 0.8])
    }

    @Test func steps_same_equipment_only_first_time() throws {
        let target = exercise("SQUAT/DUMBBELL_FRONT_SQUAT")
        let suggestion = try #require(StrengthLoadSuggestion.suggest(for: target, reps: 10, history: ["SQUAT/GOBLET_SQUAT": record(16)]))
        let steps = try #require(StrengthLoadSuggestion.steps(for: target, suggestion: suggestion))
        #expect(steps.map(\.kind) == [.firstTime])
        #expect(suggestion.weight == 12)
    }
}
