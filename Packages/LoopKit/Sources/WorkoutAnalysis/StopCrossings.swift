import FITReader
import Foundation

public enum StopCrossings {
    private typealias C = StopCrossingsConstants

    public static func places(_ pauses: [RunPause], activityId: Int64) -> [StopPlace] {
        pauses.compactMap { pause in
            guard let latitude = pause.latitude, let longitude = pause.longitude else { return nil }
            return StopPlace(activityId: activityId, latitude: latitude, longitude: longitude)
        }
    }

    public static func isRepeated(_ pause: RunPause, activityId: Int64, places: [StopPlace]) -> Bool {
        guard let latitude = pause.latitude, let longitude = pause.longitude else { return false }
        let runs = Set(places.filter { place in
            place.activityId != activityId && meters(latitude, longitude, place.latitude, place.longitude) <= C.repeatRadiusMeters
        }.map(\.activityId))
        return runs.count >= C.repeatMinimumRuns
    }

    public static func isNearMapCrossing(_ pause: RunPause, map: [String: [Coordinate]]) -> Bool {
        guard let latitude = pause.latitude, let longitude = pause.longitude else { return false }
        return neighborTiles(latitude: latitude, longitude: longitude).contains { key in
            (map[key] ?? []).contains { meters(latitude, longitude, $0.lat, $0.lon) <= C.mapRadiusMeters }
        }
    }

    public static func tile(latitude: Double, longitude: Double) -> CrossingTile {
        CrossingTile(row: Int((latitude / C.tileDegrees).rounded(.down)), column: Int((longitude / C.tileDegrees).rounded(.down)))
    }

    public static func tiles(near pause: RunPause) -> Set<CrossingTile> {
        guard let latitude = pause.latitude, let longitude = pause.longitude else { return [] }
        return tiles(latitude: latitude, longitude: longitude)
    }

    public static func tiles(latitude: Double, longitude: Double) -> Set<CrossingTile> {
        let north = C.mapRadiusMeters / C.metersPerDegree
        let east = north / max(cos(latitude * .pi / 180), C.minimumLongitudeScale)
        return Set([-1.0, 0, 1].flatMap { row in
            [-1.0, 0, 1].map { column in tile(latitude: latitude + row * north, longitude: longitude + column * east) }
        })
    }

    static func neighborTiles(latitude: Double, longitude: Double) -> [String] {
        let center = tile(latitude: latitude, longitude: longitude)
        return (-1...1).flatMap { row in (-1...1).map { column in CrossingTile(row: center.row + row, column: center.column + column).key } }
    }

    static func meters(_ latitude: Double, _ longitude: Double, _ otherLatitude: Double, _ otherLongitude: Double) -> Double {
        let north = (latitude - otherLatitude) * C.metersPerDegree
        let east = (longitude - otherLongitude) * C.metersPerDegree * cos(latitude * .pi / 180)
        return (north * north + east * east).squareRoot()
    }
}
