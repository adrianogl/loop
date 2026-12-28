import CoreGraphics
import Foundation
import GarminAPI
import Insights
import LoopCore
import Testing
@testable import loop

@Suite struct TrainerWeekStrengthSetsTests {
    private typealias F = StrengthPageFixtures
    private static let plan = StrengthPageBuilder.plan(F.workout)

    private static func sets(exercises: Int, rounds: Int) -> TrainerWeekStrengthSets? {
        let names = (0..<exercises).map { StrengthExercise(name: "Exercício \($0)", detail: nil, category: "SQUAT", exerciseKey: nil, reps: 10, seconds: nil, weight: nil) }
        let block = StrengthBlock(exercises: names, sets: rounds, restSeconds: 60)
        return TrainerWeekStrengthSets(plan: StrengthPageBuilder.plan(StrengthWorkout(id: 1, day: "2026-12-28", title: "Treino", blocks: [block])))
    }

    @Test func supersetShowsOneGroupPerExercise() throws {
        let sets = try #require(TrainerWeekStrengthSets(plan: Self.plan))
        #expect(sets.setsByExercise == [4, 3, 3, 3, 3, 2])
        #expect(TrainerWeekStrengthText.label(sets) == "18 séries, 6 exercícios, 1 bi-set")
    }

    @Test func threeExercisesInSequenceAreACircuit() throws {
        #expect(TrainerWeekStrengthText.label(try #require(Self.sets(exercises: 3, rounds: 4))) == "12 séries, 3 exercícios, 1 circuito")
        #expect(TrainerWeekStrengthText.label(try #require(Self.sets(exercises: 1, rounds: 1))) == "1 série, 1 exercício")
        #expect(Self.sets(exercises: 0, rounds: 3) == nil)
    }

    @Test func doneShowsOnlyTheRecordedSets() throws {
        let one = LiveStrengthSetResult(reps: 10, weight: 20)
        let done = ["b1e1": [one, one], "b3e1": [one, one, one], "b3e2": [one, one]]
        let record = StrengthSetsRecord(activityId: 9, origin: .live, plan: Self.plan, done: done)
        let sets = try #require(TrainerWeekStrengthSets(record: record))
        #expect(sets.setsByExercise == [2, 3, 2])
        #expect(TrainerWeekStrengthText.label(sets) == "7 séries, 3 exercícios, 1 bi-set")
    }

    @Test func unidentifiedSetsKeepOnlyTheTotal() throws {
        let record = StrengthSetsRecord(activityId: 9, origin: .garmin, plan: Self.plan, done: ["b1e1": [LiveStrengthSetResult(reps: 8, weight: 60)]], unmatched: 4)
        let sets = try #require(TrainerWeekStrengthSets(record: record))
        #expect(sets.setsByExercise.isEmpty)
        #expect(TrainerWeekStrengthText.label(sets) == "5 séries")
    }

    @Test(arguments: [1, 18, 60]) func segmentsFillTheWidth(rounds: Int) throws {
        let segments = try #require(Self.sets(exercises: 2, rounds: rounds)).segments(in: CGSize(width: 240, height: 8))
        #expect(segments.count == rounds * 2)
        #expect(segments.allSatisfy { $0.width > 0.99 })
        #expect(abs(try #require(segments.last).maxX - 240) < 0.01)
        #expect(zip(segments, segments.dropFirst()).allSatisfy { $0.maxX < $1.minX })
    }

    @Test func supersetKeepsTheSameSpacingAsTheOtherExercises() throws {
        let sets = try #require(TrainerWeekStrengthSets(plan: Self.plan))
        let segments = sets.segments(in: CGSize(width: 240, height: 8))
        let gaps = zip(segments, segments.dropFirst()).map { Int(($1.minX - $0.maxX).rounded()) }
        #expect(gaps == [3, 3, 3, 9, 3, 3, 9, 3, 3, 9, 3, 3, 9, 3, 3, 9, 3])
    }

    @Test func timeSplitsTheUnitOnlyUnderAnHour() {
        #expect(TrainerWeekStrengthText.timeParts("26 min") == ("26", "min"))
        #expect(TrainerWeekStrengthText.timeParts("1h05") == ("1h05", nil))
    }
}
