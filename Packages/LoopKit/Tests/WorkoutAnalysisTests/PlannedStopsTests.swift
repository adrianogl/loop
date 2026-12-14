import FITReader
import Testing
@testable import WorkoutAnalysis

@Suite struct PlannedStopsTests {
    private func lap(_ intensity: StepIntensity, at start: Double, seconds: Double) -> LapSummary {
        LapSummary(intensity: intensity, startOffset: start, timerSeconds: seconds, distance: intensity == .rest ? 30 : 1_000)
    }

    private var longWithRests: WorkoutStructure {
        WorkoutStructure(laps: [
            lap(.active, at: 0, seconds: 900), lap(.rest, at: 900, seconds: 60), lap(.active, at: 960, seconds: 900),
            lap(.rest, at: 1_860, seconds: 60), lap(.active, at: 1_920, seconds: 900),
        ])
    }

    @Test func stopsInsideRestLapsAreAlwaysPlanned() {
        let pauses = [
            RunPause(startMeters: 3_010, seconds: 40, startSeconds: 905),
            RunPause(startMeters: 6_030, seconds: 75, startSeconds: 1_862),
            RunPause(startMeters: 6_040, seconds: 25, startSeconds: 1_900),
        ]
        #expect(PlannedStops.unplanned(pauses, structure: longWithRests).isEmpty)
    }

    @Test func shortStopsOutsideRestsAreTolerated() {
        let pauses = [
            RunPause(startMeters: 1_480, seconds: 55, startSeconds: 455),
            RunPause(startMeters: 2_290, seconds: 10, startSeconds: 730),
            RunPause(startMeters: 4_000, seconds: 61, startSeconds: 1_200),
        ]
        #expect(PlannedStops.unplanned(pauses, structure: longWithRests).map(\.startMeters) == [4_000])
    }

    @Test func stopRightBeforeTheRestLapCountsAsTheRest() {
        let pause = RunPause(startMeters: 3_000, seconds: 80, startSeconds: 890)
        #expect(PlannedStops.unplanned([pause], structure: longWithRests).isEmpty)
    }

    @Test func withoutStructureEveryStopCountsAgainstThePlannedRests() {
        let pauses = [RunPause(startMeters: 1_000, seconds: 90, startSeconds: 300), RunPause(startMeters: 2_000, seconds: 30, startSeconds: 600)]
        #expect(PlannedStops.unplanned(pauses, structure: nil) == pauses)
    }

    @Test func continuousStructureStillToleratesShortStops() {
        let pauses = [RunPause(startMeters: 1_000, seconds: 90, startSeconds: 300), RunPause(startMeters: 2_000, seconds: 30, startSeconds: 600)]
        #expect(PlannedStops.unplanned(pauses, structure: WorkoutStructure(laps: [lap(.active, at: 0, seconds: 3_600)])) == [pauses[0]])
    }

    @Test func continuityRecordsWhenEachPauseStarts() throws {
        let samples = [
            FITSample(t: 0, distance: 0), FITSample(t: 10, distance: 35, lat: -22.9, lon: -46.9), FITSample(t: 40, distance: 36),
            FITSample(t: 50, distance: 70),
        ]
        let pause = try #require(runContinuity(samples)?.pauses.first)
        #expect(pause.startSeconds == 10)
        #expect(pause.latitude == -22.9)
        #expect(pause.longitude == -46.9)
    }

    @Test func crossingsCountOnlyStopsOutsideRests() {
        let pauses = [
            RunPause(startMeters: 1_500, seconds: 110, startSeconds: 450),
            RunPause(startMeters: 3_010, seconds: 40, startSeconds: 905),
            RunPause(startMeters: 4_000, seconds: 30, startSeconds: 1_200),
        ]
        let crossing: (RunPause) -> Bool = { $0.startMeters < 3_500 }
        #expect(PlannedStops.crossings(pauses, structure: longWithRests, isCrossing: crossing).map(\.startMeters) == [1_500])
        #expect(PlannedStops.crossings(pauses, structure: nil, isCrossing: crossing).isEmpty)
    }

    @Test func crossingStopsAreToleratedUpToTwoMinutes() {
        let continuous = WorkoutStructure(laps: [lap(.active, at: 0, seconds: 3_600)])
        let pauses = [
            RunPause(startMeters: 1_500, seconds: 110, startSeconds: 450),
            RunPause(startMeters: 3_000, seconds: 121, startSeconds: 900),
            RunPause(startMeters: 4_000, seconds: 90, startSeconds: 1_200),
        ]
        let crossing: (RunPause) -> Bool = { $0.startMeters < 3_500 }
        #expect(PlannedStops.unplanned(pauses, structure: continuous, isCrossing: crossing).map(\.startMeters) == [3_000, 4_000])
        #expect(PlannedStops.unplanned(pauses, structure: nil, isCrossing: crossing) == pauses)
    }
}
