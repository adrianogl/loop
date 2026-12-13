import FITReader
import Foundation

struct CrossingMapTile: Codable, Equatable {
    var fetchedAt: Date
    var points: [Coordinate]
}

struct CrossingMapFile: Codable, Equatable {
    var tiles: [String: CrossingMapTile] = [:]
    var failedAt: [String: Date] = [:]
}

struct OverpassResponse: Decodable {
    struct Element: Decodable {
        let lat: Double?
        let lon: Double?
    }

    let elements: [Element]
    let remark: String?
}

actor CrossingMapRefreshGate {
    static let shared = CrossingMapRefreshGate()
    private var running = false

    func enter() -> Bool {
        guard !running else { return false }
        running = true
        return true
    }

    func leave() {
        running = false
    }
}
