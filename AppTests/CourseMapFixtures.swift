import Foundation
import Insights
import LoopCore
import Metrics
@testable import loop

enum CourseMapFixtures {
    static let grades = [(from: 900.0, to: 1_850.0, grade: 0.037), (from: 1_850.0, to: 18_000.0, grade: -0.002)]

    static func course(_ kind: CourseKind = .pointToPoint, meters: Double = 18_000, marks: [Double] = []) -> SavedCourse {
        var course = CourseTerrainFixtures.course("Orla", kind: kind, meters: meters, grades: grades)
        let points = CourseResolver.measured(course)
        course.marks = marks.enumerated().compactMap { index, meters in
            CourseRouteDrawing.point(at: meters, points).map {
                CourseMark(id: "\(index)", kind: index == 0 ? .water : .crossing, meters: meters, lat: $0.latitude, lon: $0.longitude)
            }
        }
        return course
    }

    static func easy(_ meters: Double = 12_000) -> TrainerWorkout {
        TrainerWorkout(
            day: CourseTerrainFixtures.tuesday, kind: .easy, title: "Rodagem", totalMeters: meters,
            steps: [TrainerStep(kind: .steady, meters: meters, paceLow: 290, paceHigh: 304)], rationale: "r"
        )
    }

    static func plan(_ course: SavedCourse, _ workout: TrainerWorkout) -> CourseMapPlan {
        let resolved = CourseResolver.resolved(course, workout: workout, source: .override)
        return CourseMapPlan(resolved, workout: CourseResolver.coursed(workout, resolved))
    }
}
