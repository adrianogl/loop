import Foundation
import GarminAPI
import Insights
import LoopCore
import Metrics
@testable import loop

enum CourseTerrainFixtures {
    static let tuesday = Day(iso: "2026-12-01")!
    private static let step = 50.0
    private static let baseAltitude = 100.0

    static func course(_ name: String, kind: CourseKind = .loop, meters: Double, grades: [(from: Double, to: Double, grade: Double)] = []) -> SavedCourse {
        var altitude = baseAltitude
        let source = CourseRouteFixtures.course(name, kind: kind, meters: meters, altitude: false)
        let count = Int(meters / step)
        guard let first = source.points.first, let last = source.points.last else { return source }
        var result = source
        result.points = (0...count).map { index in
            let distance = Double(index) * step
            if index > 0, let grade = grades.first(where: { distance > $0.from && distance <= $0.to })?.grade { altitude += grade * step }
            return CoursePoint(lat: first.lat + (last.lat - first.lat) * distance / meters, lon: first.lon, alt: altitude)
        }
        return result
    }

    static var hills: TrainerWorkout {
        TrainerWorkout(
            day: tuesday, kind: .vo2max, title: "Subidas", totalMeters: 6_200,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 320, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 8, meters: 200), TrainerStep(kind: .recovery, repeats: 7, meters: 200),
            ], rationale: "r", variant: .hills
        )
    }

    static var hillRun: TrainerWorkout {
        TrainerWorkout(
            day: tuesday, kind: .easy, title: "Rodagem com subidas", totalMeters: 8_000,
            steps: [
                TrainerStep(kind: .steady, meters: 6_900, paceLow: 320, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 6, meters: 100), TrainerStep(kind: .recovery, repeats: 5, meters: 100),
            ], rationale: "r", variant: .hillSprints
        )
    }

    static var threshold: TrainerWorkout {
        TrainerWorkout(
            day: tuesday, kind: .threshold, title: "Limiar", totalMeters: 9_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 320, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 250, paceHigh: 258),
                TrainerStep(kind: .recovery, repeats: 2, meters: 0, restSeconds: 90),
            ], rationale: "r"
        )
    }
}
