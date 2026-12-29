import Foundation
import Insights

enum CourseLibraryConstants {
    static let fileName = "course-library.json"
    static let blobId = "courseLibrary"
    static let syncedStampKey = "courseLibrarySynced"
    static let documentStampKey = "courseLibraryDocument"
    static let coursedRunsKey = "trainerCoursedRuns"
    static let maximumPoints = 500
    static let loopClosingMeters = 200.0
    static let pickStepMeters = 100.0
    static let hillNeed = CourseHillNeed(hillMeters: 200, approachMeters: 3_000, repeats: 8)
    static let hillRunNeed = CourseHillNeed(hillMeters: 100, approachMeters: 6_800, repeats: 6)
}
