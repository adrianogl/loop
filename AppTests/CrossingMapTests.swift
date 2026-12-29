import FITReader
import Foundation
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct CrossingMapTests {
    private let tile = CrossingTile(row: -459, column: -939)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func requestSendsOnlyTheTileBox() throws {
        let request = try #require(CrossingMap.request(tile))
        let body = try #require(request.httpBody.flatMap { String(data: $0, encoding: .utf8) })
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "User-Agent") == "loop")
        let query = try #require(body.removingPercentEncoding)
        #expect(query.contains("traffic_signals|crossing"))
        #expect(query.contains("(\(tile.south),\(tile.west),\(tile.north),\(tile.east))"))
    }

    @Test func parseKeepsNodesWithCoordinates() {
        let json = #"{"elements":[{"type":"node","id":1,"lat":-22.93,"lon":-46.94},{"type":"node","id":2}]}"#
        #expect(CrossingMap.parse(Data(json.utf8)) == [Coordinate(lat: -22.93, lon: -46.94)])
        #expect(CrossingMap.parse(Data("erro".utf8)) == nil)
        #expect(CrossingMap.parse(Data(#"{"elements":[],"remark":"runtime error: Query timed out"}"#.utf8)) == nil)
    }

    @Test func pendingSkipsFreshTilesAndRecentFailures() {
        let fresh = CrossingTile(row: 1, column: 1)
        let old = CrossingTile(row: 1, column: 2)
        let failed = CrossingTile(row: 1, column: 3)
        let missing = CrossingTile(row: 1, column: 4)
        let file = CrossingMapFile(
            tiles: [
                fresh.key: CrossingMapTile(fetchedAt: now.addingTimeInterval(-86_400), points: []),
                old.key: CrossingMapTile(fetchedAt: now.addingTimeInterval(-91 * 86_400), points: []),
            ],
            failedAt: [failed.key: now.addingTimeInterval(-3_600)]
        )
        #expect(CrossingMap.pending([fresh, old, failed, missing], file: file, now: now) == [old, missing])
    }

    @Test func prunedKeepsOnlyTilesOfRecentPauses() {
        let recent = CrossingTile(row: 1, column: 1)
        let gone = CrossingTile(row: 1, column: 2)
        let file = CrossingMapFile(
            tiles: [
                recent.key: CrossingMapTile(fetchedAt: now, points: []),
                gone.key: CrossingMapTile(fetchedAt: now, points: []),
            ],
            failedAt: [recent.key: now, gone.key: now]
        )
        let kept = CrossingMap.pruned(file, keeping: [recent])
        #expect(Array(kept.tiles.keys) == [recent.key])
        #expect(Array(kept.failedAt.keys) == [recent.key])
    }

    @Test func writingTheFileChangesTheRevision() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("crossing-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let before = CrossingMapStore.revision
        CrossingMapStore.write(CrossingMapFile(), to: url)
        #expect(CrossingMapStore.revision > before)
    }

    @Test func waiterReturnsOnTheFirstFinishAndIgnoresTheRest() async {
        let waiter = CrossingMapWaiter()
        Task { waiter.finish() }
        await waiter.wait()
        waiter.finish()
        await waiter.wait()
    }

    @Test func concurrentRecordsKeepEveryTile() async {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("crossing-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let tiles = (0..<40).map { CrossingTile(row: 1, column: $0) }

        await withTaskGroup(of: Void.self) { group in
            for tile in tiles {
                group.addTask { [now] in
                    CrossingMapStore.record(tile.column.isMultiple(of: 4) ? nil : [], for: tile, at: now, to: url)
                }
            }
        }

        let file = CrossingMapStore.read(from: url)
        #expect(file.tiles.count == 30)
        #expect(file.failedAt.count == 10)
    }

    @Test func fileRoundTrips() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("crossing-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let file = CrossingMapFile(tiles: [tile.key: CrossingMapTile(fetchedAt: now, points: [Coordinate(lat: -22.93, lon: -46.94)])])
        CrossingMapStore.write(file, to: url)
        #expect(CrossingMapStore.read(from: url) == file)
        #expect(CrossingMapStore.points(from: url) == [tile.key: [Coordinate(lat: -22.93, lon: -46.94)]])
    }
}
