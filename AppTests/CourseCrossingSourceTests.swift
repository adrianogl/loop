import FITReader
import Foundation
import GarminAPI
import Synchronization
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct CourseCrossingSourceTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("crossing-\(UUID().uuidString).json")

    private func path(tiles: Int, from start: Double = 0.01) -> [GarminCoursePoint] {
        GarminCourses.measured([(0.025, start, nil), (0.025, start + 0.05 * Double(tiles - 1), nil)])
    }

    private var short: [GarminCoursePoint] {
        GarminCourses.measured([(0.025, 0.01, nil), (0.025, 0.02, nil)])
    }

    private func tile(_ column: Int) -> CrossingTile { CrossingTile(row: 0, column: column) }

    private func point(_ column: Int) -> Coordinate { Coordinate(lat: 0.025, lon: Double(column) * 0.05 + 0.02) }

    private func source(_ log: CrossingCalls, failing: Set<Int> = []) -> CourseCrossingSource {
        CourseCrossingSource(url: url, now: { [now] in now }) { tile in
            log.add(tile)
            return failing.contains(tile.column) ? nil : [Coordinate(lat: 0.025, lon: Double(tile.column) * 0.05 + 0.02)]
        }
    }

    @Test func cachedTilesAreNotFetchedAgain() async {
        defer { try? FileManager.default.removeItem(at: url) }
        let log = CrossingCalls()
        CrossingMapStore.write(CrossingMapFile(tiles: [tile(0).key: CrossingMapTile(fetchedAt: now, points: [point(7)])]), to: url)

        let found = await source(log).crossings(along: path(tiles: 2), retrying: false)

        #expect(log.tiles == [tile(1)])
        #expect(found.points.sorted { $0.lon < $1.lon } == [point(1), point(7)])
        #expect(found.gap == .none)
        #expect(CrossingMapStore.read(from: url).tiles.count == 2)
    }

    @Test func missingTileFailsButKeepsTheOthers() async {
        defer { try? FileManager.default.removeItem(at: url) }

        let found = await source(CrossingCalls(), failing: [1]).crossings(along: path(tiles: 2), retrying: false)

        #expect(found.points == [point(0)])
        #expect(found.gap == .failed)
        #expect(CrossingMapStore.read(from: url).failedAt[tile(1).key] == now)
    }

    @Test func recentFailureIsOnlyTriedAgainOnRetry() async {
        defer { try? FileManager.default.removeItem(at: url) }
        CrossingMapStore.write(CrossingMapFile(failedAt: [tile(0).key: now.addingTimeInterval(-60)]), to: url)
        let log = CrossingCalls()

        let first = await source(log).crossings(along: short, retrying: false)
        #expect(first == CourseCrossingSearch(points: [], gap: .failed))
        #expect(log.tiles.isEmpty)

        let again = await source(log).crossings(along: short, retrying: true)
        #expect(again.gap == .none)
        #expect(log.tiles == [tile(0)])
        #expect(CrossingMapStore.read(from: url).failedAt.isEmpty)
    }

    @Test func staleTileStaysWhenTheRefreshFails() async {
        defer { try? FileManager.default.removeItem(at: url) }
        let old = CrossingMapTile(fetchedAt: now.addingTimeInterval(-91 * 86_400), points: [point(3)])
        CrossingMapStore.write(CrossingMapFile(tiles: [tile(0).key: old]), to: url)
        let log = CrossingCalls()

        let found = await source(log, failing: [0]).crossings(along: short, retrying: false)

        #expect(log.tiles == [tile(0)])
        #expect(found == CourseCrossingSearch(points: [point(3)], gap: .none))
    }

    @Test func longPathTakesTheSixTilesWithTheLongestStretch() async {
        defer { try? FileManager.default.removeItem(at: url) }
        let log = CrossingCalls()

        let found = await source(log).crossings(along: path(tiles: 8, from: 0.04), retrying: false)

        #expect(log.tiles.count == 6)
        #expect(!log.tiles.contains(tile(0)))
        #expect(found.gap == .tooLong)
    }
}

final class CrossingCalls: Sendable {
    private let calls = Mutex<[CrossingTile]>([])

    var tiles: [CrossingTile] { calls.withLock { $0 } }

    func add(_ tile: CrossingTile) {
        calls.withLock { $0.append(tile) }
    }
}
