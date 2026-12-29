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

enum CourseEditorSelection: Equatable {
    case point(Int)
    case leg(Int, at: Coordinate)
    case closing(at: Coordinate)
}

struct CourseEditorHighlight: Equatable {
    var legs: [[Coordinate]] = []
    var ends: [Coordinate] = []
    var point: Coordinate?
}

enum CourseEditorChange {
    case tap
    case edit(CourseEditorDrawing)
}

struct CourseEditorTap: Codable, Sendable, Equatable {
    let id: Int
    var point: Coordinate
    var isFreehand: Bool
    var leg: CourseEditorLeg?
    var closing: CourseEditorLeg?
    var isClosingFreehand: Bool?

    var closesFreehand: Bool { isClosingFreehand ?? isFreehand }
}

enum CourseEditorJob: Equatable {
    case leg(Int)
    case closing(Int)
}
