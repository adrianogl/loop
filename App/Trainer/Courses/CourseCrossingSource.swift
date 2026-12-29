import FITReader
import Foundation
import GarminAPI
import Metrics
import WorkoutAnalysis

struct CourseCrossingSource: CourseCrossingSearching {
    private typealias C = CourseMarksConstants

    var url: URL? = CrossingMapStore.fileURL
    var now: @Sendable () -> Date = { .now }
    var fetch: @Sendable (CrossingTile) async -> [Coordinate]? = { await CrossingMap.fetch($0, session: Self.session) }

    private static let session = URLSession(configuration: .ephemeral)

    func crossings(along path: [GarminCoursePoint], retrying: Bool) async -> CourseCrossingSearch {
        let ranked = Self.tiles(along: path)
        let chosen = Array(ranked.prefix(C.maximumTiles))
        var tiles = CrossingMapStore.read(from: url).tiles.mapValues(\.points)
        let pending = CrossingMap.pending(
            Set(chosen), file: CrossingMapStore.read(from: url), now: now(), limit: C.maximumTiles, retriesFailures: retrying
        )
        for start in stride(from: 0, to: pending.count, by: C.tilesAtOnce) {
            for (tile, points) in await fetched(pending[start..<min(start + C.tilesAtOnce, pending.count)]) {
                tiles[tile.key] = points
            }
        }
        let isMissing = chosen.contains { tiles[$0.key] == nil }
        return CourseCrossingSearch(
            points: chosen.flatMap { tiles[$0.key] ?? [] }, gap: isMissing ? .failed : ranked.count > chosen.count ? .tooLong : .none
        )
    }

    static func tiles(along path: [GarminCoursePoint]) -> [CrossingTile] {
        var samples: [CrossingTile: Int] = [:]
        for point in CourseAltitudeSource.refined(path, every: C.tileStepMeters) {
            for tile in StopCrossings.tiles(latitude: point.lat, longitude: point.lon) { samples[tile, default: 0] += 0 }
            samples[StopCrossings.tile(latitude: point.lat, longitude: point.lon), default: 0] += 1
        }
        return samples.sorted { ($1.value, $0.key.row, $0.key.column) < ($0.value, $1.key.row, $1.key.column) }.map(\.key)
    }

    private func fetched(_ tiles: ArraySlice<CrossingTile>) async -> [CrossingTile: [Coordinate]] {
        await withTaskGroup(of: (CrossingTile, [Coordinate]?).self) { group in
            for tile in tiles { group.addTask { (tile, await fetch(tile)) } }
            var result: [CrossingTile: [Coordinate]] = [:]
            for await (tile, points) in group where !Task.isCancelled {
                CrossingMapStore.record(points, for: tile, at: now(), to: url)
                result[tile] = points
            }
            return result
        }
    }
}
