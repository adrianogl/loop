import Foundation

enum CrossingMapConstants {
    static let endpoint = "https://overpass-api.de/api/interpreter"
    static let userAgent = "loop"
    static let formField = "data"
    static let contentType = "application/x-www-form-urlencoded"
    static let fileName = "crossing-map.json"
    static let maxAge: TimeInterval = 90 * 86_400
    static let retryAfter: TimeInterval = 86_400
    static let tilesPerRefresh = 4
    static let requestTimeout: TimeInterval = 40
    static let closeWaitLimit = Duration.seconds(20)
    static let okStatus = 200

    static func query(south: Double, west: Double, north: Double, east: Double) -> String {
        "[out:json][timeout:30];node[highway~\"^(traffic_signals|crossing)$\"](\(south),\(west),\(north),\(east));out skel;"
    }
}
