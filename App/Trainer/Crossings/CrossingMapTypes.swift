import FITReader
import Foundation
import Synchronization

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
    private var current: Task<Void, Never>?

    func run(_ work: @escaping @Sendable () async -> Void) async {
        if let current {
            await current.value
            return
        }
        let task = Task { await work() }
        current = task
        await task.value
        current = nil
    }
}

final class CrossingMapWaiter: Sendable {
    private let state = Mutex<(done: Bool, continuation: CheckedContinuation<Void, Never>?)>((false, nil))

    func wait() async {
        await withCheckedContinuation { continuation in
            let finished = state.withLock { state in
                if state.done { return true }
                state.continuation = continuation
                return false
            }
            if finished { continuation.resume() }
        }
    }

    func finish() {
        let continuation = state.withLock { state in
            state.done = true
            let waiting = state.continuation
            state.continuation = nil
            return waiting
        }
        continuation?.resume()
    }
}
