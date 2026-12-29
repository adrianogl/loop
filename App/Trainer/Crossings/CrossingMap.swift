import FITReader
import Foundation
import WorkoutAnalysis

enum CrossingMap {
    private typealias C = CrossingMapConstants

    nonisolated static func request(_ tile: CrossingTile) -> URLRequest? {
        guard let url = URL(string: C.endpoint) else { return nil }
        let query = C.query(south: tile.south, west: tile.west, north: tile.north, east: tile.east)
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: C.requestTimeout)
        request.httpMethod = "POST"
        request.setValue(C.contentType, forHTTPHeaderField: "Content-Type")
        request.setValue(C.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = Data("\(C.formField)=\(encoded)".utf8)
        return request
    }

    nonisolated static func parse(_ data: Data) -> [Coordinate]? {
        guard let response = try? JSONDecoder().decode(OverpassResponse.self, from: data), response.remark == nil else { return nil }
        return response.elements.compactMap { element in
            guard let lat = element.lat, let lon = element.lon else { return nil }
            return Coordinate(lat: lat, lon: lon)
        }
    }

    nonisolated static func fetch(_ tile: CrossingTile, session: URLSession) async -> [Coordinate]? {
        guard let request = request(tile),
              let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == C.okStatus else { return nil }
        return parse(data)
    }

    nonisolated static func pruned(_ file: CrossingMapFile, keeping tiles: Set<CrossingTile>) -> CrossingMapFile {
        let keys = Set(tiles.map(\.key))
        return CrossingMapFile(tiles: file.tiles.filter { keys.contains($0.key) }, failedAt: file.failedAt.filter { keys.contains($0.key) })
    }

    nonisolated static func pending(
        _ tiles: Set<CrossingTile>, file: CrossingMapFile, now: Date, limit: Int = CrossingMapConstants.tilesPerRefresh, retriesFailures: Bool = false
    ) -> [CrossingTile] {
        tiles
            .filter { tile in
                if !retriesFailures, let failed = file.failedAt[tile.key], now.timeIntervalSince(failed) < C.retryAfter { return false }
                guard let stored = file.tiles[tile.key] else { return true }
                return now.timeIntervalSince(stored.fetchedAt) >= C.maxAge
            }
            .sorted { ($0.row, $0.column) < ($1.row, $1.column) }
            .prefix(limit)
            .map { $0 }
    }
}
