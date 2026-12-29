import Foundation
import GarminAPI
import Metrics
@testable import loop

enum CourseAltitudeGap: CaseIterable {
    case first, middle, last
}

enum CourseRouteFixtures {
    private static let gapMeters = 150.0
    private static let samples = 200
    private static let metersPerDegree = 111_000.0

    static func course(_ name: String = "Volta da lagoa", kind: CourseKind = .loop, meters: Double, altitude: Bool = true) -> SavedCourse {
        let degrees = meters / metersPerDegree
        let scale = meters / (measured(points(degrees: degrees, altitude: false)).last?.distance ?? meters)
        let points = points(degrees: degrees * scale, altitude: altitude)
        return SavedCourse(id: name.lowercased(), name: name, garminCourseId: nil, origin: .garmin, kind: kind, meters: meters, gain: 60, points: points)
    }

    static func resolved(_ course: SavedCourse, meters: Double) -> ResolvedCourse {
        ResolvedCourse(course: course, source: .type(.long), route: CourseResolver.route(course, meters: meters))
    }

    static func withoutAltitude(_ course: SavedCourse, gap: CourseAltitudeGap) -> SavedCourse {
        let distances = measured(course.points).map(\.distance)
        let total = distances.last ?? 0
        var result = course
        result.points = zip(course.points, distances).map { point, distance in
            let isMissing = switch gap {
            case .first: distance <= gapMeters
            case .middle: abs(distance - total / 2) <= gapMeters
            case .last: distance >= total - gapMeters
            }
            return CoursePoint(lat: point.lat, lon: point.lon, alt: isMissing ? nil : point.alt)
        }
        return result
    }

    private static func measured(_ points: [CoursePoint]) -> [GarminCoursePoint] {
        GarminCourses.measured(points.map { ($0.lat, $0.lon, $0.alt) })
    }

    private static func points(degrees: Double, altitude: Bool) -> [CoursePoint] {
        (0...samples).map { index in
            let fraction = Double(index) / Double(samples)
            return CoursePoint(lat: -10 + fraction * degrees, lon: -50, alt: altitude ? 100 + 30 * sin(fraction * 4 * .pi) : nil)
        }
    }
}
