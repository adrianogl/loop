import GarminAPI
import Metrics

struct CourseProfilePoint: Equatable {
    let meters: Double
    let altitude: Double
}

struct CourseRouteDrawing {
    let used: [GarminCoursePoint]
    let rest: [GarminCoursePoint]
    let usedSegments: [CourseSegment]
    let segments: [CourseSegment]
    let turn: GarminCoursePoint?
    let finish: GarminCoursePoint?
    let stop: GarminCoursePoint?
    let turns: [Double]
    let profile: [CourseProfilePoint]
    let climb: Double?
    let hill: [GarminCoursePoint]
    let totalMeters: Double
    let marks: [CourseMark]
    let markPositions: CourseMarkPositions
    var showsDirection = true
    var framesRest = false
}
