import CoreTransferable
import Foundation
import GarminAPI
import Metrics

typealias CourseCreate = @Sendable (String, [GarminCoursePoint]) async throws -> GarminCourseSummary

@MainActor
protocol CourseStoring {
    func store(_ course: SavedCourse, binding: CourseWorkoutType?) async -> CourseSaveResult
}

enum CourseSpan: String, Hashable, CaseIterable, Identifiable {
    case lap
    case whole

    var id: String { rawValue }
}

struct CourseSaveOptions: Equatable {
    let track: [GarminCoursePoint]
    let lap: [GarminCoursePoint]?
    let approach: [GarminCoursePoint]?
    let lapCount: Int

    var defaultSpan: CourseSpan { lap == nil ? .whole : .lap }
}

struct CourseDraft: Equatable {
    var name = ""
    var kind: CourseKind = .loop
    var span: CourseSpan = .whole
    var binding: CourseWorkoutType?
}

enum CourseSaveResult: Equatable {
    case garmin(SavedCourse)
    case appOnly(SavedCourse)

    var course: SavedCourse {
        switch self {
        case .garmin(let course), .appOnly(let course): course
        }
    }
}

struct CourseGPXFile: Transferable {
    let name: String
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .gpx) { $0.data }
            .suggestedFileName { $0.name + CourseSaveConstants.gpxExtension }
    }
}
