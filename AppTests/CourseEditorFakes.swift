import FITReader
import Foundation
import GarminAPI
@testable import loop

enum EditorPlane {
    static func point(_ east: Double, _ north: Double) -> Coordinate {
        Coordinate(lat: north / 111_194.93, lon: east / 111_194.93)
    }
}

@MainActor
enum EditorWait {
    static func until(_ condition: () -> Bool) async {
        for _ in 0..<2_000 where !condition() { try? await Task.sleep(for: .milliseconds(1)) }
    }

    static func forPendingWork() async {
        try? await Task.sleep(for: .milliseconds(30))
    }
}

@MainActor
final class FakeCourseRouter: CourseRouting {
    typealias Answer = @MainActor (Coordinate, Coordinate) throws -> [Coordinate]

    private(set) var calls: [(from: Coordinate, to: Coordinate)] = []
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
    private(set) var answered: Set<Int> = []
    var heldCalls: Set<Int> = []
    var answer: Answer

    init(answer: @escaping Answer = { [$0, $1] }) {
        self.answer = answer
    }

    func path(from: Coordinate, to: Coordinate) async throws -> [Coordinate] {
        let index = calls.count
        calls.append((from, to))
        if heldCalls.contains(index) {
            await withCheckedContinuation { waiting[index] = $0 }
        }
        answered.insert(index)
        return try answer(from, to)
    }

    func waitForCall(_ index: Int) async {
        await EditorWait.until { self.waiting[index] != nil }
    }

    func release(_ index: Int) {
        waiting.removeValue(forKey: index)?.resume()
    }
}

@MainActor
final class FakeCourseElevation: CourseElevating {
    private(set) var requests: [[GarminCoursePoint]] = []
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
    private(set) var answered: Set<Int> = []
    var heldCalls: Set<Int> = []
    var altitude: (@MainActor (GarminCoursePoint) -> Double)?

    init(altitude: (@MainActor (GarminCoursePoint) -> Double)? = { $0.distance / 100 }) {
        self.altitude = altitude
    }

    func elevation(of path: [GarminCoursePoint]) async -> [GarminCoursePoint]? {
        let index = requests.count
        requests.append(path)
        if heldCalls.contains(index) {
            await withCheckedContinuation { waiting[index] = $0 }
        }
        answered.insert(index)
        guard let altitude else { return nil }
        return path.map { GarminCoursePoint(latitude: $0.latitude, longitude: $0.longitude, altitude: altitude($0), distance: $0.distance) }
    }

    func waitForCall(_ index: Int) async {
        await EditorWait.until { self.waiting[index] != nil }
    }

    func release(_ index: Int) {
        waiting.removeValue(forKey: index)?.resume()
    }
}

@MainActor
final class FakeCourseCrossings: CourseCrossingSearching {
    private(set) var requests: [(path: [GarminCoursePoint], retrying: Bool)] = []
    private var waiting: CheckedContinuation<Void, Never>?
    var isHeld = false
    let found: CourseCrossingSearch

    init(_ points: [Coordinate], gap: CourseCrossingGap = .none) {
        found = CourseCrossingSearch(points: points, gap: gap)
    }

    func crossings(along path: [GarminCoursePoint], retrying: Bool) async -> CourseCrossingSearch {
        requests.append((path, retrying))
        if isHeld { await withCheckedContinuation { waiting = $0 } }
        return found
    }

    func release() {
        isHeld = false
        waiting?.resume()
        waiting = nil
    }
}

@MainActor
final class FakeCourseStore: CourseStoring {
    private(set) var stored: [(course: SavedCourse, binding: CourseWorkoutType?)] = []
    private let fails: Bool

    init(fails: Bool = false) {
        self.fails = fails
    }

    func store(_ course: SavedCourse, binding: CourseWorkoutType?) async -> CourseSaveResult {
        stored.append((course, binding))
        await Task.yield()
        return fails ? .appOnly(course) : .garmin(course)
    }
}
