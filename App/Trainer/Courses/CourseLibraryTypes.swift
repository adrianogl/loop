import Foundation
import Metrics
import WorkoutAnalysis

enum CourseOrigin: String, Codable, Sendable {
    case garmin
    case appOnly
}

enum CourseWorkoutType: String, Codable, CodingKeyRepresentable, Sendable, CaseIterable, Identifiable {
    case long
    case mediumLong
    case easy
    case optionalEasy
    case threshold
    case vo2max

    var id: String { rawValue }
}

struct CoursePoint: Codable, Sendable, Equatable, Hashable {
    var lat: Double
    var lon: Double
    var alt: Double?
}

struct SavedCourse: Codable, Sendable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var garminCourseId: Int64?
    var origin: CourseOrigin
    var kind: CourseKind
    var meters: Double
    var gain: Double
    var points: [CoursePoint]
}

struct CourseDayBinding: Codable, Sendable, Equatable, Hashable, Identifiable {
    var weekday: Int
    var type: CourseWorkoutType
    var courseId: String?

    var id: String { "\(weekday)-\(type.rawValue)" }
}

struct CourseLibrary: Codable, Sendable, Equatable {
    var courses: [SavedCourse] = []
    var typeBindings: [CourseWorkoutType: String] = [:]
    var dayBindings: [CourseDayBinding] = []

    func course(_ id: String?) -> SavedCourse? {
        id.flatMap { id in courses.first { $0.id == id } }
    }
}

struct CourseLibraryDocument: Codable, Sendable, Equatable, Identifiable {
    var library: CourseLibrary
    var updatedAt: Date

    var id: String { CourseLibraryConstants.blobId }

    static let empty = CourseLibraryDocument(library: CourseLibrary(), updatedAt: .distantPast)
}

enum CourseSource: Equatable, Sendable {
    case override
    case day(CourseDayBinding)
    case type(CourseWorkoutType)
}

struct ResolvedCourse: Equatable, Sendable {
    let course: SavedCourse
    let source: CourseSource
    let route: CourseRoute
}

enum CoursePickerChoice: Equatable, Hashable {
    case standard
    case none
    case course(String)

    var courseId: String? {
        if case .course(let id) = self { return id }
        return nil
    }
}

struct CoursedRun: Codable, Sendable, Equatable {
    var title: String
    var courseId: String
    var targets: CourseAdjustment
}
