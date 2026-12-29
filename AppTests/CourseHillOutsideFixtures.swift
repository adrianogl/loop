import Foundation
import Insights
import LoopCore
import Metrics
@testable import loop

enum CourseHillOutsideFixtures {
    static let baseAltitude = 100.0

    static func course(_ name: String, kind: CourseKind = .outAndBack, meters: Double, altitude: (Double) -> Double) -> SavedCourse {
        var course = CourseRouteFixtures.course(name, kind: kind, meters: meters, altitude: false)
        let last = Double(course.points.count - 1)
        course.points = course.points.enumerated().map { index, point in
            CoursePoint(lat: point.lat, lon: point.lon, alt: altitude(meters * Double(index) / last))
        }
        return course
    }

    static func climb(_ name: String = "Clube", kind: CourseKind = .outAndBack, meters: Double = 383, grade: Double = 0.05) -> SavedCourse {
        course(name, kind: kind, meters: meters) { baseAltitude + $0 * grade }
    }

    static var flatThenClimb: SavedCourse {
        course("Rampa", meters: 750) { baseAltitude + max($0 - 350, 0) * 0.05 }
    }

    static var climbThenFlat: SavedCourse {
        course("Orla", meters: 5_000) { baseAltitude + min($0, 200) * 0.05 }
    }

    static var longRise: SavedCourse {
        course("Serra", meters: 5_000) { baseAltitude + $0 * 0.03 + min(max($0 - 2_000, 0), 200) * 0.02 }
    }

    static var hillRun: TrainerWorkout {
        TrainerWorkout(
            day: CourseTerrainFixtures.tuesday, kind: .easy, title: "Rodagem com subidas 9 km", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .steady, meters: 7_800, paceLow: 320, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 6, meters: 100), TrainerStep(kind: .recovery, repeats: 5, meters: 100),
            ], rationale: "r", variant: .hillSprints
        )
    }
}
