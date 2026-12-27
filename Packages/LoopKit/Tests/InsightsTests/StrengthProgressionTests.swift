import Testing
import LoopCore
@testable import Insights

@Suite struct StrengthProgressionTests {
    private let day = Day(iso: "2026-11-23")!

    private func record(_ weight: Double, reps: Int?, closed: Bool = true, daysAgo: Int = 7) -> StrengthLoadRecord {
        StrengthLoadRecord(weight: weight, completedAllSets: closed, day: day.adding(days: -daysAgo).iso, reps: reps)
    }

    private func load(_ records: [StrengthLoadRecord], reps: Int? = 10, equipment: StrengthEquipment? = .barbell, recovery: Bool = false) -> Double? {
        StrengthProgression.load(reps: reps, equipment: equipment, records: records, day: day, isRecoveryWeek: recovery)
    }

    @Test func risesByTheEquipmentIncrement() {
        #expect(load([record(60, reps: 10)]) == 62.5)
        #expect(load([record(160, reps: 10)]) == 165)
        #expect(load([record(20, reps: 10)], equipment: .dumbbell) == 21)
        #expect(load([record(24, reps: 10)], equipment: .kettlebell) == 26)
        #expect(load([record(61, reps: 10)]) == 62.5)
    }

    @Test func repeatsWhenTheIncrementPassesTenPercent() {
        #expect(load([record(25, reps: 10)]) == 27.5)
        #expect(load([record(22.5, reps: 10)]) == 22.5)
        #expect(load([record(8, reps: 10)], equipment: .dumbbell) == 8)
        #expect(load([record(16, reps: 10)], equipment: .kettlebell) == 16)
    }

    @Test func everyRiseIsAMultipleOfTheIncrementAndStaysUnderTenPercent() {
        for (equipment, step) in StrengthLoadSuggestionConstants.increments {
            for count in 1...80 {
                let weight = Double(count) * step
                let next = StrengthProgression.next(StrengthLoadRecord(weight: weight, completedAllSets: true), equipment: equipment)
                #expect(next >= weight && next <= weight * 1.1 + 0.001)
                #expect((next / step).rounded() * step == next)
            }
        }
    }

    @Test func repeatsWithoutProofThatEverySetClosed() {
        #expect(load([record(60, reps: 10, closed: false)]) == 60)
        #expect(load([record(60, reps: nil)]) == 60)
    }

    @Test func usesOnlyTheSameRepetitionsToRise() {
        #expect(load([record(100, reps: 6, daysAgo: 3), record(60, reps: 10)]) == 62.5)
        #expect(load([record(60, reps: 12)]) == 60)
        #expect(load([record(100, reps: 6)]) == nil)
        #expect(load([record(100, reps: 6), record(100, reps: nil, daysAgo: 1)]) == nil)
    }

    @Test func recoveryWeekNeverRises() {
        #expect(load([record(60, reps: 10)], recovery: true) == 60)
    }

    @Test func oldRecordRepeats() {
        #expect(load([record(60, reps: 10, daysAgo: 28)]) == 62.5)
        #expect(load([record(60, reps: 10, daysAgo: 29)]) == 60)
        #expect(StrengthProgression.load(reps: 10, equipment: .barbell, records: [record(60, reps: 10)], day: nil) == 60)
    }

    @Test func timedExerciseRepeatsTheLoad() {
        #expect(load([record(24, reps: nil)], reps: nil, equipment: .kettlebell) == 24)
    }

    @Test func generatorAppliesTheRule() throws {
        let session = TrainerStrengthSession(weekday: 1, group: .lower, legLoad: .heavy, name: "x", source: .trainer, intensity: .heavy, minutes: 45, place: .gym)
        let main = StrengthGenerator.workout(for: session, context: StrengthContext()).exercises[0]
        func weight(_ records: [StrengthLoadRecord], recovery: Bool = false) -> Double? {
            let context = StrengthContext(isRecoveryWeek: recovery, loads: [main.exerciseId: records], day: day)
            return StrengthGenerator.workout(for: session, context: context).exercises.first { $0.exerciseId == main.exerciseId }?.weight
        }
        #expect(main.reps == 6)
        #expect(weight([record(100, reps: 6)]) == 102.5)
        #expect(weight([record(100, reps: 6)], recovery: true) == 100)
        #expect(weight([record(100, reps: 3)]) == nil)
    }
}
