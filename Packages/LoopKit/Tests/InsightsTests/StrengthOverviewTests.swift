import GarminAPI
import Testing
@testable import Insights

@Suite struct StrengthOverviewTests {
    private func exercise(
        _ id: String, _ name: String = "Agachamento", category: String? = "SQUAT", key: String? = nil, reps: Int? = 8, seconds: Int? = nil, weight: Double? = 60, perSide: Bool = false
    ) -> LiveStrengthExercise {
        LiveStrengthExercise(
            id: id, name: name, category: category, exerciseKey: key, loadKey: name.lowercased(), kind: seconds == nil ? .reps : .timed, reps: reps, seconds: seconds,
            weight: weight, bodyweight: weight == nil, perSide: perSide
        )
    }

    private func plan(_ blocks: [(rounds: Int, exercises: [LiveStrengthExercise])]) -> LiveStrengthPlan {
        LiveStrengthPlan(day: "2026-01-05", title: "Treino", source: .mfit, blocks: blocks.enumerated().map {
            LiveStrengthBlock(id: "b\($0.offset + 1)", exercises: $0.element.exercises, rounds: $0.element.rounds, restSeconds: 60)
        })
    }

    private func set(_ reps: Int?, _ weight: Double?) -> LiveStrengthSetResult { LiveStrengthSetResult(reps: reps, weight: weight) }

    @Test func plannedVolumeMultipliesSetsRepsLoadAndSides() {
        let plank = exercise("c", "Prancha", category: "PLANK", key: "PLANK/PLANK", reps: nil, seconds: 40, weight: nil)
        #expect(StrengthOverview.plannedVolume(plan([(4, [exercise("a")]), (3, [exercise("b", reps: 10, weight: 10, perSide: true)]), (2, [plank])])) == 2_520)
    }

    @Test func plannedVolumeIsHiddenWhenALoadIsUnknown() {
        let unknown = exercise("b", "Supino", category: "BENCH_PRESS", weight: nil)
        #expect(StrengthOverview.plannedVolume(plan([(4, [exercise("a")]), (3, [unknown])])) == nil)
        #expect(StrengthOverview.plannedVolume(plan([(4, [exercise("a")]), (3, [unknown])]), bodyweightKeys: ["supino"]) == 1_920)
        #expect(StrengthOverview.plannedVolume(plan([(4, [exercise("a", reps: nil)])])) == nil)
        let pushUp = exercise("b", "Flexão", category: "PUSH_UP", key: "PUSH_UP/PUSH_UP", weight: nil)
        #expect(StrengthOverview.plannedVolume(plan([(4, [exercise("a")]), (3, [pushUp])])) == 1_920)
        #expect(StrengthOverview.plannedVolume(plan([(3, [pushUp])])) == nil)
    }

    @Test func doneVolumeNeedsEveryLoadUnlessTheWatchKnowsItIsBodyweight() {
        let supino = exercise("b", "Supino", category: "BENCH_PRESS", weight: nil)
        let session = plan([(2, [exercise("a")]), (1, [supino])])
        let done = ["a": [set(8, 60), set(6, 60)], "b": [set(10, nil)]]
        #expect(StrengthOverview.doneVolume(session, done: done, trustsPlannedBodyweight: true) == 840)
        #expect(StrengthOverview.doneVolume(session, done: done, trustsPlannedBodyweight: false) == nil)
        #expect(StrengthOverview.doneVolume(session, done: ["a": [set(nil, 60)]], trustsPlannedBodyweight: false) == nil)
    }

    @Test func loadDecidesTheFitBeforeRepetitions() {
        let squat = exercise("a")
        #expect(StrengthOverview.fit(squat, set: set(8, 60)) == .asPlanned)
        #expect(StrengthOverview.fit(squat, set: set(6, 62.5)) == .above)
        #expect(StrengthOverview.fit(squat, set: set(12, 55)) == .below)
        #expect(StrengthOverview.fit(squat, set: set(9, 60)) == .above)
        #expect(StrengthOverview.fit(squat, set: set(7, 60)) == .below)
        #expect(StrengthOverview.fit(squat, set: set(nil, 60)) == .asPlanned)
        #expect(StrengthOverview.fit(squat, set: set(8, nil)) == nil)
        #expect(StrengthOverview.fit(squat, set: set(6, nil)) == .below)
        #expect(StrengthOverview.fit(exercise("a", reps: nil, weight: nil), set: set(8, 20)) == nil)
        let plank = exercise("c", reps: nil, seconds: 40, weight: nil)
        #expect(StrengthOverview.fit(plank, set: LiveStrengthSetResult(seconds: 35)) == .below)
        #expect(StrengthOverview.fit(plank, set: LiveStrengthSetResult(seconds: 45)) == .above)
        #expect(StrengthOverview.fit(plank, set: LiveStrengthSetResult()) == nil)
    }

    @Test func musclesCountPrimaryWholeAndSecondaryHalf() {
        let result = StrengthOverview.muscles([
            StrengthMuscleEntry(category: "SQUAT", sets: 4), StrengthMuscleEntry(category: "LEG_CURL", sets: 3), StrengthMuscleEntry(category: "PLANK", sets: 2),
            StrengthMuscleEntry(category: "PLYO", catalogId: "PLYO/BOX_JUMP", sets: 3), StrengthMuscleEntry(category: nil, sets: 1),
        ])
        #expect(result.sets == 13)
        #expect(result.legSets == 10)
        #expect(result.unmappedSets == 4)
        #expect(result.totals.first { $0.group == .glutes }?.sets == 5.5)
        #expect(result.totals.first?.group == .glutes)
        #expect(result.levels[.glutes] == 2)
    }

    @Test func assignsGarminSetsByKeyThenCategoryAndKeepsExtras() {
        let back = exercise("a", key: "SQUAT/BARBELL_BACK_SQUAT")
        let extensora = exercise("b", "Cadeira extensora", category: "LEG_EXTENSION", weight: 35)
        let plank = exercise("c", "Prancha", category: "PLANK", reps: nil, seconds: 40, weight: nil)
        let result = StrengthOverview.assign([
            StrengthSet(category: "SQUAT", exerciseKey: "BARBELL_BACK_SQUAT", reps: 8, weight: 60),
            StrengthSet(category: "SQUAT", exerciseKey: nil, reps: 12, weight: 35),
            StrengthSet(category: "PLANK", exerciseKey: nil, reps: nil, weight: nil, seconds: 39.6),
            StrengthSet(category: "PLANK", exerciseKey: nil, reps: nil, weight: nil, seconds: 20),
            StrengthSet(category: "ROW", exerciseKey: nil, reps: 10, weight: 20),
        ], to: plan([(1, [back]), (1, [extensora]), (1, [plank])]))
        #expect(result.done["a"] == [set(8, 60)])
        #expect(result.done["b"] == [set(12, 35)])
        #expect(result.done["c"]?.map(\.seconds) == [40, 20])
        #expect(result.unmatched == 1)
    }

    @Test func filledUsesTheTargetWhenTheWatchKeptThePlannedRepetitions() {
        var session = LiveStrengthSession(plan: plan([(3, [exercise("a")])]))
        session.done = ["a": [set(nil, 60), set(6, 60)]]
        #expect(StrengthOverview.filled(session)["a"] == [set(8, 60), set(6, 60)])
    }
}
