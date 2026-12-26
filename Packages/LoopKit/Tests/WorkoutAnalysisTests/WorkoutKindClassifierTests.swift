import FITReader
import Foundation
import Storage
import Testing
@testable import WorkoutAnalysis

@Suite struct WorkoutKindClassifierTests {
    private func record(_ name: String, meters: Double, workoutName: String? = nil, structure: WorkoutStructure? = nil) -> ActivityRecord {
        ActivityRecord(
            activityId: 1, typeKey: "running", name: name, start: .now, distance: meters, duration: meters / 3,
            workoutName: workoutName, structureData: structure.map { try! JSONEncoder().encode($0) }
        )
    }

    private func kind(_ record: ActivityRecord) -> RunKind {
        classifyRun(record, longGoalKm: 16, raceGoalKms: [10])
    }

    @Test(arguments: [
        ("Ritmo de maratona 20 km", true), ("Marathon pace", true), ("Ritmo de meia maratona", false), ("Half marathon pace", false), ("Limiar 10 km", false),
    ])
    func recognizesMarathonPaceByName(name: String, expected: Bool) {
        #expect(isMarathonPaceByName(record(name, meters: 20_000)) == expected)
        #expect(isMarathonPaceByName(record("Corrida", meters: 20_000, workoutName: name)) == expected)
    }

    @Test func prescribedRepeatsAreIntervals() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 1_000), target: .open),
            PrescribedStep(index: 1, intensity: .recovery, duration: .time(seconds: 90), target: .open),
            PrescribedStep(index: 2, intensity: .other, duration: .repeatSteps(fromIndex: 0, count: 6), target: .open),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: "Rodagem", steps: steps))

        #expect(kind(record("Corrida", meters: 9_000, structure: structure)) == .intervals)
    }

    @Test func easyRunWithStridesStaysEasy() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 10_000), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 100), target: .open),
            PrescribedStep(index: 2, intensity: .rest, duration: .time(seconds: 60), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 6), target: .open),
        ]
        let active = LapSummary(intensity: .active, startOffset: 0, timerSeconds: 22, distance: 100)
        let rest = LapSummary(intensity: .rest, startOffset: 0, timerSeconds: 60, distance: 40)
        let laps = [active, rest, active, rest, active, rest]
        let named = WorkoutStructure(prescription: WorkoutPrescription(name: "Rodagem 11 km", steps: steps), laps: laps)
        let unnamed = WorkoutStructure(prescription: WorkoutPrescription(steps: steps), laps: laps)

        #expect(kind(record("Corrida", meters: 11_200, structure: named)) == .easy)
        #expect(kind(record("Corrida", meters: 11_200, structure: unnamed)) == .easy)
    }

    @Test func shortRepsAboveTheStridesVolumeStayIntervals() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 200), target: .open),
            PrescribedStep(index: 1, intensity: .recovery, duration: .distance(meters: 200), target: .open),
            PrescribedStep(index: 2, intensity: .other, duration: .repeatSteps(fromIndex: 0, count: 8), target: .open),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: "Subidas 8 km", steps: steps))

        #expect(kind(record("Corrida", meters: 8_000, structure: structure)) == .intervals)
    }

    @Test func recoveryHillsStayIntervals() {
        let steps = [
            PrescribedStep(index: 0, intensity: .warmup, duration: .distance(meters: 3_000), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 200), target: .open),
            PrescribedStep(index: 2, intensity: .recovery, duration: .distance(meters: 200), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 6), target: .open),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: "Subidas 7 km", steps: steps))

        #expect(kind(record("Corrida", meters: 7_000, structure: structure)) == .intervals)
    }

    @Test func fractionedThresholdWithRepeatsIsTempo() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 2_000), target: .open),
            PrescribedStep(index: 1, intensity: .rest, duration: .time(seconds: 60), target: .open),
            PrescribedStep(index: 2, intensity: .other, duration: .repeatSteps(fromIndex: 0, count: 3), target: .open),
        ]
        let threshold = WorkoutStructure(prescription: WorkoutPrescription(name: "Limiar qua 09/12", steps: steps))
        let vo2 = WorkoutStructure(prescription: WorkoutPrescription(name: "VO2 máx qui 10/12", steps: steps))

        #expect(kind(record("Corrida", meters: 10_000, structure: threshold)) == .tempo)
        #expect(kind(record("Corrida", meters: 9_000, structure: vo2)) == .intervals)
        #expect(kind(record("Corrida", meters: 9_000, workoutName: "Tiros no ritmo", structure: threshold)) == .intervals)
    }

    @Test func racePaceWithRepeatsStaysIntervals() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 4_000), target: .open),
            PrescribedStep(index: 1, intensity: .rest, duration: .time(seconds: 90), target: .open),
            PrescribedStep(index: 2, intensity: .other, duration: .repeatSteps(fromIndex: 0, count: 3), target: .open),
        ]
        let racePace = WorkoutStructure(prescription: WorkoutPrescription(name: "Ritmo de prova qua 09/12", steps: steps))

        #expect(kind(record("Corrida", meters: 16_000, structure: racePace)) == .intervals)
    }

    @Test func namesDecideWhenThereIsNoPrescription() {
        #expect(kind(record("Corrida", meters: 8_000, workoutName: "Longão progressivo")) == .long)
        #expect(kind(record("Corrida", meters: 8_000, workoutName: "Ritmo 5k")) == .tempo)
        #expect(kind(record("Corrida", meters: 8_000, workoutName: "Regenerativo")) == .easy)
        #expect(kind(record("Corrida", meters: 8_000, workoutName: "Teste de 10 km")) == .race)
        #expect(kind(record("Corrida", meters: 8_000, workoutName: "Tiros curtos")) == .intervals)
    }

    @Test func distanceDecidesWhenTheNameSaysNothing() {
        #expect(kind(record("Corrida", meters: 12_660)) == .easy)
        #expect(kind(record("Corrida", meters: 16_200)) == .long)
        #expect(kind(record("Corrida", meters: 10_050)) == .race)
        #expect(kind(record("Corrida", meters: 9_000)) == .easy)
    }

    @Test func repeatedActiveLapsAreIntervals() {
        let active = LapSummary(intensity: .active, startOffset: 0, timerSeconds: 240, distance: 1_000)
        let recovery = LapSummary(intensity: .recovery, startOffset: 0, timerSeconds: 90, distance: 250)
        let structure = WorkoutStructure(laps: [active, recovery, active, recovery, active])

        #expect(kind(record("Corrida", meters: 7_000, structure: structure)) == .intervals)
    }

    @Test func longRunRuleUsesNameAndDistance() {
        #expect(isLongRun(name: "Longão", distanceMeters: 5_000, goalKm: 16))
        #expect(isLongRun(name: "Corrida", distanceMeters: 14_200, goalKm: 16))
        #expect(!isLongRun(name: "Corrida", distanceMeters: 13_900, goalKm: 16))
        #expect(!isLongRun(name: "Rodagem", distanceMeters: 16_000, goalKm: 16))
        #expect(!isLongRun(name: "Tiros", distanceMeters: 16_000, goalKm: 16))
    }
}
