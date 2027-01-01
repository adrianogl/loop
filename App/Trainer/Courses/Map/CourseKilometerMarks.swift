import CoreGraphics
import Foundation
import GarminAPI
import Metrics

enum CourseKilometerMarks {
    private typealias C = CourseMapPageConstants

    static func marks(_ path: [GarminCoursePoint], avoiding pins: [GarminCoursePoint], pointsPerMeter: Double) -> [CourseKilometerMark] {
        guard let first = path.first, let last = path.last, pointsPerMeter > 0 else { return [] }
        let projection = PlaneProjection(lat: first.latitude, lon: first.longitude)
        let plane = { (point: GarminCoursePoint) in projection.plane(lat: point.latitude, lon: point.longitude) }
        let line = path.map(plane)
        var taken = pins.map(plane)
        var marks: [CourseKilometerMark] = []
        for kilometer in kilometers(from: first.distance, to: last.distance, pointsPerMeter: pointsPerMeter) {
            let meters = Double(kilometer) * 1_000
            guard let point = CourseRouteDrawing.point(at: meters, path),
                  let before = CourseRouteDrawing.point(at: max(meters - C.directionMeters, first.distance), path),
                  let after = CourseRouteDrawing.point(at: min(meters + C.directionMeters, last.distance), path) else { continue }
            let sides = sides(of: plane(point), from: plane(before), to: plane(after), reach: C.kilometerMarkOffset / pointsPerMeter)
            let clearances = sides.map { clearance($0, line) * pointsPerMeter }
            let isRightFree = clearances[0] >= C.kilometerMarkClearance || clearances[0] >= clearances[1]
            let side = isRightFree ? sides[0] : sides[1]
            guard taken.allSatisfy({ hypot($0.x - side.x, $0.y - side.y) * pointsPerMeter >= C.kilometerMarkSpacing }) else { continue }
            taken.append(side)
            let place = plane(point)
            marks.append(CourseKilometerMark(
                kilometer: kilometer, point: point,
                offset: CGSize(width: (side.x - place.x) * pointsPerMeter, height: (place.y - side.y) * pointsPerMeter)
            ))
        }
        return marks
    }

    static func kilometers(from start: Double, to end: Double, pointsPerMeter: Double) -> [Int] {
        let step = C.kilometerSteps.first { Double($0) * 1_000 * pointsPerMeter >= C.kilometerMarkMinimumGap } ?? C.kilometerSteps.last ?? 1
        let first = Int((start / 1_000).rounded(.down)) + 1
        let last = Int((end / 1_000).rounded(.up)) - 1
        return first <= last ? (first...last).filter { $0.isMultiple(of: step) } : []
    }

    private static func sides(of place: PlanePoint, from start: PlanePoint, to end: PlanePoint, reach: Double) -> [PlanePoint] {
        let east = end.x - start.x
        let north = end.y - start.y
        let length = max(hypot(east, north), .leastNonzeroMagnitude)
        let across = (x: north / length * reach, y: -east / length * reach)
        return [PlanePoint(x: place.x + across.x, y: place.y + across.y), PlanePoint(x: place.x - across.x, y: place.y - across.y)]
    }

    private static func clearance(_ place: PlanePoint, _ line: [PlanePoint]) -> Double {
        zip(line, line.dropFirst()).map { PlaneProjection.foot(of: place, from: $0, to: $1).offset }.min() ?? .infinity
    }
}
