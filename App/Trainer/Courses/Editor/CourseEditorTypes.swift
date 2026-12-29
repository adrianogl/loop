import FITReader
import GarminAPI

protocol CourseRouting: Sendable {
    func path(from: Coordinate, to: Coordinate) async throws -> [Coordinate]
}

protocol CourseElevating: Sendable {
    func elevation(of path: [GarminCoursePoint]) async -> [GarminCoursePoint]?
}

enum CourseRouterError: Error {
    case noRoute
    case timedOut
}

enum CourseEditorPhase: Equatable {
    case drawing
    case marking
    case closed
}

enum CourseEditorToolTone {
    case plain
    case active
    case chosen
}

enum CourseEditorElevation: Equatable {
    case none
    case loading
    case unavailable
    case ready([GarminCoursePoint])
}

struct CourseEditorProfile: Equatable {
    let gain: Double
    let points: [CourseProfilePoint]
    let turns: [Double]
    let meters: Double
}

struct CourseEditorLeg: Codable, Sendable, Equatable {
    let points: [Coordinate]
    var isStraight = false
}

struct CourseEditorTap: Codable, Sendable, Equatable {
    let id: Int
    let point: Coordinate
    let isFreehand: Bool
    var leg: CourseEditorLeg?
    var closing: CourseEditorLeg?
}

enum CourseEditorJob: Equatable {
    case leg(Int)
    case closing(Int)
}
