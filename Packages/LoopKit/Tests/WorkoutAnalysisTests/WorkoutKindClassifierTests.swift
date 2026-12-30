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
        classifyRun(record, longGoalKm: 16)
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
        #expect(kind(record("Corrida", meters: 10_050)) == .easy)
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

    @Test(arguments: ["Média-longa 14 km", "Media longa 16 km", "Média-longa 21 km"])
    func mediumLongIsAnEasyRun(name: String) {
        #expect(kind(record("Corrida", meters: 14_300, workoutName: name)) == .easy)
        #expect(kind(record("Corrida", meters: 21_100, workoutName: name)) == .easy)
        #expect(!isLongRun(name: name, distanceMeters: 16_000, goalKm: nil))
    }

    @Test func longRunWithRepeatedBlocksStaysLong() {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 9_000), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 3_000), target: .open),
            PrescribedStep(index: 2, intensity: .recovery, duration: .distance(meters: 1_000), target: .open),
            PrescribedStep(index: 3, intensity: .other, duration: .repeatSteps(fromIndex: 1, count: 2), target: .open),
            PrescribedStep(index: 4, intensity: .active, duration: .distance(meters: 3_000), target: .open),
        ]
        let blocks = WorkoutStructure(prescription: WorkoutPrescription(name: "Longão 20 km", steps: steps))
        let progressive = WorkoutStructure(prescription: WorkoutPrescription(name: "Longão progressivo 20 km", steps: steps))

        #expect(kind(record("Corrida", meters: 20_000, workoutName: "Longão 20 km", structure: blocks)) == .long)
        #expect(kind(record("Corrida", meters: 20_000, structure: progressive)) == .long)
    }

    @Test(arguments: ["Opcional 10 km", "Corrida fácil", "Rodagem 10 km", "Corrida"])
    func raceDistanceAloneIsNotARace(name: String) {
        #expect(kind(record("Corrida", meters: 10_050, workoutName: name)) == .easy)
        #expect(kind(record("Corrida", meters: 21_100, workoutName: "Média-longa 21 km")) == .easy)
    }

    @Test func linkedOrNamedRaceIsARace() {
        #expect(classifyRun(record("Corrida", meters: 10_050), longGoalKm: nil, isRace: true) == .race)
        #expect(classifyRun(record("Corrida", meters: 21_100, workoutName: "Rodagem"), longGoalKm: nil, isRace: true) == .race)
        #expect(kind(record("Corrida", meters: 10_050, workoutName: "Prova 10 km")) == .race)
        #expect(kind(record("Prova de rua", meters: 5_020)) == .race)
    }

    @Test func racePaceIsAWorkoutNotARace() {
        #expect(kind(record("Corrida", meters: 13_000, workoutName: "Ritmo de prova 13 km")) == .intervals)
        #expect(kind(record("Corrida", meters: 10_000, workoutName: "Ritmo de prova 10 km")) == .intervals)
    }

    @Test(arguments: ["Ritmo específico 13 km", "Ritmo especifico qua 09/12", "Pace-alvo 11 km"])
    func goalPaceInASingleBlockIsNotThreshold(name: String) {
        let steps = [PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 10_000), target: .speed(low: 3.6, high: 3.8))]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps))

        #expect(kind(record("Corrida", meters: 13_000, workoutName: name)) == .intervals)
        #expect(kind(record("Corrida", meters: 13_000, structure: structure)) == .intervals)
    }

    @Test(arguments: [("Ritmo de prova 15 km", RunKind.intervals), ("Ritmo específico 15 km", .intervals), ("Pace-alvo 11 km", .intervals), ("Limiar 15 km", .tempo), ("Corrida", .tempo)])
    func thresholdZoneDoesNotTurnGoalPaceIntoThreshold(name: String, expected: RunKind) {
        let steps = [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 4_000), target: .heartRateZone(4)),
            PrescribedStep(index: 1, intensity: .rest, duration: .time(seconds: 90), target: .open),
            PrescribedStep(index: 2, intensity: .other, duration: .repeatSteps(fromIndex: 0, count: 3), target: .open),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps))

        #expect(kind(record("Corrida", meters: 15_000, structure: structure)) == expected)
    }

    @Test(arguments: [("VO2 9 km", true), ("VO2 máx qui 10/12", true), ("Tiros 6 × 1 km", true), ("Intervalado", true),
                      ("Tiros curtos 8 km", false), ("Subidas 7 km", false), ("Pace-alvo 11 km", false), ("Ritmo de prova 11 km", false), ("Ritmo específico 13 km", false),
                      ("Fartlek 8 km", false), ("Longão 20 km", false), ("Corrida", false)])
    func recognizesVO2SessionsByName(name: String, expected: Bool) {
        #expect(isVO2SessionByName(record("Corrida", meters: 9_000, workoutName: name)) == expected)
    }
}
