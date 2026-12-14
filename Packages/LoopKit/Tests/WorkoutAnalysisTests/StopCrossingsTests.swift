import FITReader
import Testing
@testable import WorkoutAnalysis

@Suite struct StopCrossingsTests {
    private let latitude = -22.9
    private let longitude = -46.9
    private let degreesPerTenMeters = 10 / 111_320.0

    private func pause(north meters: Double = 0) -> RunPause {
        RunPause(startMeters: 1_000, seconds: 50, latitude: latitude + meters / 111_320, longitude: longitude)
    }

    @Test func stopRepeatedInTwoOtherRunsIsACrossing() {
        let places = [
            StopPlace(activityId: 2, latitude: latitude + 2 * degreesPerTenMeters, longitude: longitude),
            StopPlace(activityId: 3, latitude: latitude, longitude: longitude + degreesPerTenMeters),
        ]
        #expect(StopCrossings.isRepeated(pause(), activityId: 1, places: places))
    }

    @Test func oneOtherRunOrTheSameRunIsNotEnough() {
        let places = [
            StopPlace(activityId: 1, latitude: latitude, longitude: longitude),
            StopPlace(activityId: 2, latitude: latitude, longitude: longitude),
            StopPlace(activityId: 2, latitude: latitude, longitude: longitude),
        ]
        #expect(!StopCrossings.isRepeated(pause(), activityId: 1, places: places))
    }

    @Test func stopsFartherThanThirtyMetersDoNotCount() {
        let places = [
            StopPlace(activityId: 2, latitude: latitude + 4 * degreesPerTenMeters, longitude: longitude),
            StopPlace(activityId: 3, latitude: latitude + 4 * degreesPerTenMeters, longitude: longitude),
        ]
        #expect(!StopCrossings.isRepeated(pause(), activityId: 1, places: places))
        #expect(StopCrossings.isRepeated(pause(north: 30), activityId: 1, places: places))
    }

    @Test func stopWithoutCoordinatesIsNeverACrossing() {
        let places = [StopPlace(activityId: 2, latitude: latitude, longitude: longitude), StopPlace(activityId: 3, latitude: latitude, longitude: longitude)]
        #expect(!StopCrossings.isRepeated(RunPause(startMeters: 1_000, seconds: 50), activityId: 1, places: places))
    }

    @Test func placesKeepOnlyStopsWithCoordinates() {
        let places = StopCrossings.places([pause(), RunPause(startMeters: 2_000, seconds: 30)], activityId: 7)
        #expect(places == [StopPlace(activityId: 7, latitude: latitude, longitude: longitude)])
    }
}

@Suite struct StopCrossingsMapTests {
    @Test func stopNearAMappedCrossingCountsAcrossTileBorders() {
        let border = 0.05 * -459
        let pause = RunPause(startMeters: 1_000, seconds: 90, latitude: border + 5 / 111_320, longitude: -46.94)
        let below = StopCrossings.tile(latitude: border - 10 / 111_320, longitude: -46.94)
        #expect(below != StopCrossings.tile(latitude: pause.latitude!, longitude: -46.94))
        let map = [below.key: [Coordinate(lat: border - 10 / 111_320, lon: -46.94)]]
        #expect(StopCrossings.isNearMapCrossing(pause, map: map))
        #expect(!StopCrossings.isNearMapCrossing(RunPause(startMeters: 1_000, seconds: 90, latitude: border + 40 / 111_320, longitude: -46.94), map: map))
    }

    @Test func stopNearTheBorderAlsoAsksForTheNeighborTile() {
        let border = 0.05 * -459
        let near = RunPause(startMeters: 0, seconds: 90, latitude: border + 10 / 111_320, longitude: -46.925)
        let middle = RunPause(startMeters: 0, seconds: 90, latitude: border + 0.025, longitude: -46.925)
        #expect(StopCrossings.tiles(near: near).count == 2)
        #expect(StopCrossings.tiles(near: middle).count == 1)
        #expect(StopCrossings.tiles(near: RunPause(startMeters: 0, seconds: 90)).isEmpty)
    }

    @Test func tileBoxCoversItsPoint() {
        let tile = StopCrossings.tile(latitude: -22.93, longitude: -46.94)
        #expect(tile.south <= -22.93 && -22.93 < tile.north)
        #expect(tile.west <= -46.94 && -46.94 < tile.east)
    }
}
