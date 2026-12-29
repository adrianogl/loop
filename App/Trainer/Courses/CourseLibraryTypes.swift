import Foundation
import Insights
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
    case hillRun
    case optionalEasy
    case threshold
    case vo2max
    case hills

    var id: String { rawValue }
}

struct CoursePoint: Codable, Sendable, Equatable, Hashable {
    var lat: Double
    var lon: Double
    var alt: Double?
}

enum CourseMarkKind: String, Codable, Sendable {
    case water
    case crossing
}

struct CourseMark: Codable, Sendable, Equatable, Hashable, Identifiable {
    var id: String
    var kind: CourseMarkKind
    var meters: Double
    var lat: Double
    var lon: Double
}

struct SavedCourse: Sendable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var garminCourseId: Int64?
    var origin: CourseOrigin
    var kind: CourseKind
    var meters: Double
    var gain: Double
    var points: [CoursePoint]
    var marks: [CourseMark] = []
}

extension SavedCourse: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, garminCourseId, origin, kind, meters, gain, points, marks
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        garminCourseId = try values.decodeIfPresent(Int64.self, forKey: .garminCourseId)
        origin = try values.decode(CourseOrigin.self, forKey: .origin)
        kind = try values.decode(CourseKind.self, forKey: .kind)
        meters = try values.decode(Double.self, forKey: .meters)
        gain = try values.decode(Double.self, forKey: .gain)
        points = try values.decode([CoursePoint].self, forKey: .points)
        marks = try values.decodeIfPresent([CourseMark].self, forKey: .marks) ?? []
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(name, forKey: .name)
        try values.encodeIfPresent(garminCourseId, forKey: .garminCourseId)
        try values.encode(origin, forKey: .origin)
        try values.encode(kind, forKey: .kind)
        try values.encode(meters, forKey: .meters)
        try values.encode(gain, forKey: .gain)
        try values.encode(points, forKey: .points)
        if !marks.isEmpty { try values.encode(marks, forKey: .marks) }
    }
}

struct CourseDayBinding: Sendable, Equatable, Hashable, Identifiable {
    var weekday: Int
    var type: CourseWorkoutType
    var courseIds: [String]

    var id: String { "\(weekday)-\(type.rawValue)" }
}

extension CourseDayBinding: Codable {
    private enum CodingKeys: String, CodingKey {
        case weekday, type, courseId, courseIds
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        weekday = try values.decode(Int.self, forKey: .weekday)
        type = try values.decode(CourseWorkoutType.self, forKey: .type)
        let first = try values.decodeIfPresent(String.self, forKey: .courseId)
        courseIds = try values.decodeIfPresent([String].self, forKey: .courseIds) ?? [first].compactMap { $0 }
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(weekday, forKey: .weekday)
        try values.encode(type, forKey: .type)
        try values.encodeIfPresent(courseIds.first, forKey: .courseId)
        if courseIds.count > 1 { try values.encode(courseIds, forKey: .courseIds) }
    }
}

struct CourseLibrary: Sendable, Equatable {
    var courses: [SavedCourse] = []
    var typeBindings: [CourseWorkoutType: [String]] = [:]
    var dayBindings: [CourseDayBinding] = []

    func course(_ id: String?) -> SavedCourse? {
        id.flatMap { id in courses.first { $0.id == id } }
    }

    func courses(_ ids: [String]) -> [SavedCourse] {
        courses.filter { ids.contains($0.id) }
    }

    func dayBinding(weekday: Int, type: CourseWorkoutType) -> CourseDayBinding? {
        dayBindings.first { $0.weekday == weekday && $0.type == type }
    }
}

extension CourseLibrary: Codable {
    private enum CodingKeys: String, CodingKey {
        case courses, typeBindings, typeCourses, dayBindings
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        courses = try values.decode([CourseLenient<SavedCourse>].self, forKey: .courses).compactMap(\.value)
        let first = try values.decodeIfPresent([String: String].self, forKey: .typeBindings) ?? [:]
        let lists = try values.decodeIfPresent([String: [String]].self, forKey: .typeCourses) ?? [:]
        typeBindings = CourseWorkoutType.allCases.reduce(into: [:]) { bindings, type in
            let ids = lists[type.rawValue] ?? [first[type.rawValue]].compactMap { $0 }
            if !ids.isEmpty { bindings[type] = ids }
        }
        dayBindings = try values.decodeIfPresent([CourseLenient<CourseDayBinding>].self, forKey: .dayBindings)?.compactMap(\.value) ?? []
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(courses, forKey: .courses)
        let bound = typeBindings.filter { !$0.value.isEmpty }
        try values.encode(bound.compactMapValues(\.first), forKey: .typeBindings)
        let lists = bound.filter { $0.value.count > 1 }
        if !lists.isEmpty { try values.encode(lists, forKey: .typeCourses) }
        try values.encode(dayBindings, forKey: .dayBindings)
    }
}

struct CourseLenient<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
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
    var options = 1
    var hill: CourseHillPlan?
    var fast: CourseFastPart?
}

struct CourseHillPlan: Equatable, Sendable {
    let hill: CourseHill
    let repeats: Int
    var outside: CourseOutsidePart?
}

struct CourseOutsidePart: Equatable, Sendable {
    let meters: Double
    let isWarmup: Bool
}

struct CourseFastPart: Equatable, Sendable {
    let startMeters: Double
    let endMeters: Double
    let unevenMeters: Double
    let isFlat: Bool
    let isStrides: Bool
}

enum CoursePickReason: Equatable, Sendable {
    case closest
    case flattest
    case nearestHill
}

struct CourseBindingOptions: Equatable, Sendable {
    let source: CourseSource
    let courses: [SavedCourse]
    let picked: SavedCourse?
    var reason = CoursePickReason.closest
}

struct CourseResolution {
    let workout: TrainerWorkout
    let choice: CourseChoice?
    let resolved: ResolvedCourse?
}

struct CoursePickerGroup: Equatable, Identifiable {
    let title: String
    let courses: [SavedCourse]
    var picked: String?
    var meters: Double = 0
    var reason = CoursePickReason.closest

    var id: String { title }
}

enum CoursePickerChoice: Equatable, Hashable {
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
