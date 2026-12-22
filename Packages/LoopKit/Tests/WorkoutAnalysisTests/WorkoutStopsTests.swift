import FITReader
import Testing
@testable import WorkoutAnalysis

@Suite struct WorkoutStopsTests {
    private var rested: WorkoutStructure {
        WorkoutStructure(laps: [lap(.active, at: 0, seconds: 600), lap(.rest, at: 600, seconds: 90), lap(.active, at: 690, seconds: 600)])
    }

    private func lap(_ intensity: StepIntensity, at start: Double, seconds: Double) -> LapSummary {
        LapSummary(intensity: intensity, startOffset: start, timerSeconds: seconds, distance: intensity == .rest ? 30 : 1_000)
    }

    @Test func joinsStopsCloserThanFiftyMetersAndHidesShortOnes() {
        let stops = WorkoutStops.list([
            RunPause(startMeters: 1_000, seconds: 15, startSeconds: 300),
            RunPause(startMeters: 1_040, seconds: 12, startSeconds: 330),
            RunPause(startMeters: 2_500, seconds: 19, startSeconds: 800),
            RunPause(startMeters: 3_000, seconds: 20, startSeconds: 1_000),
        ], structure: nil)
        #expect(stops.map(\.seconds) == [27, 20])
        #expect(stops.map(\.number) == [1, 2])
        #expect(stops.map(\.startMeters) == [1_000, 3_000])
    }

    @Test func reasonFollowsRestThenCrossingThenHabit() {
        let pauses = [
            RunPause(startMeters: 2_000, seconds: 90, startSeconds: 605),
            RunPause(startMeters: 2_500, seconds: 40, startSeconds: 850),
            RunPause(startMeters: 3_000, seconds: 40, startSeconds: 1_000),
            RunPause(startMeters: 3_500, seconds: 40, startSeconds: 1_150),
        ]
        let stops = WorkoutStops.list(
            pauses, structure: rested,
            isCrossing: { $0.startMeters <= 2_500 }, isHabitual: { $0.startMeters <= 3_000 }
        )
        #expect(stops.map(\.reason) == [.plannedRest, .crossing, .habitual, .unknown])
    }

    @Test func sharesOnePinForStopsAtTheSamePlace() {
        let stops = WorkoutStops.list([
            RunPause(startMeters: 1_000, seconds: 30, latitude: -19.9, longitude: -43.9),
            RunPause(startMeters: 5_000, seconds: 30, latitude: -19.95, longitude: -43.9),
            RunPause(startMeters: 9_000, seconds: 30, latitude: -19.9001, longitude: -43.9),
            RunPause(startMeters: 9_500, seconds: 30),
        ], structure: nil)
        #expect(WorkoutStops.pins(stops).map(\.numbers) == [[1, 3], [2]])
    }
}
