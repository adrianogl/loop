import Foundation

private typealias C = CourseSegmentsConstants

extension CourseSegments {
    public static func unevenMeters(
        profile: [(distance: Double, altitude: Double)], route: CourseRoute, stretches: [CourseStretchRange]
    ) -> Double? {
        let distances = profile.map(\.distance)
        guard profile.count > 1, let first = distances.min(), let last = distances.max(), last > first else { return nil }
        let uneven = segments(profile: profile, route: route).filter { $0.kind != .flat }
        return stretches.reduce(0.0) { total, stretch in
            total + uneven.reduce(0.0) { sum, segment in
                sum + max(min(stretch.endMeters, segment.endMeters) - max(stretch.startMeters, segment.startMeters), 0)
            }
        }
    }

    public static func hill(
        profile: [(distance: Double, altitude: Double)], kind: CourseKind, hillMeters: Double, approachMeters: Double
    ) -> CourseHill? {
        let points = profile.sorted { $0.distance < $1.distance }
        guard let first = points.first, let last = points.last, hillMeters > 0 else { return nil }
        let courseMeters = last.distance - first.distance
        let approachOutside = !hasFlatStretch(points)
        var best: CourseHill?
        for start in windowStarts(courseMeters: courseMeters, hillMeters: hillMeters, reachesTheEnd: approachOutside) {
            for climbsForward in [true, false] {
                let foot = climbsForward ? start : start + hillMeters
                let top = climbsForward ? start + hillMeters : start
                guard let grade = climbGrade(points, from: foot, to: top),
                      approachOutside
                      || CourseRoute.toHill(kind: kind, courseMeters: courseMeters, approachMeters: approachMeters, footMeters: foot) != nil
                else { continue }
                let hill = CourseHill(footMeters: foot, topMeters: top, grade: grade, approachOutside: approachOutside)
                if best.map({ isBetter(hill, than: $0, points: points) }) ?? true { best = hill }
            }
        }
        return best
    }

    private static func windowStarts(courseMeters: Double, hillMeters: Double, reachesTheEnd: Bool) -> [Double] {
        let last = courseMeters - hillMeters
        guard last >= -C.positionToleranceMeters else { return [] }
        var starts = Array(stride(from: 0.0, through: last + C.positionToleranceMeters, by: C.sampleMeters))
        if reachesTheEnd, let final = starts.last, last - final > C.positionToleranceMeters { starts.append(last) }
        return starts
    }

    static func hasFlatStretch(_ profile: [(distance: Double, altitude: Double)]) -> Bool {
        let points = profile.sorted { $0.distance < $1.distance }
        guard let first = points.first, let last = points.last, last.distance > first.distance else { return false }
        return legSegments(points, minimumMeters: C.minimumSegmentMeters).contains {
            $0.kind == .flat && $0.meters >= C.minimumSegmentMeters - C.positionToleranceMeters
        }
    }

    private static func isBetter(_ hill: CourseHill, than other: CourseHill, points: [(distance: Double, altitude: Double)]) -> Bool {
        if hill.isIdeal != other.isIdeal { return hill.isIdeal }
        if hill.approachOutside {
            let lower = footAltitude(other, points) - footAltitude(hill, points)
            if abs(lower) > C.hillFootAltitudeTolerance { return lower > 0 }
        }
        return roundedFoot(hill) < roundedFoot(other)
    }

    private static func footAltitude(_ hill: CourseHill, _ points: [(distance: Double, altitude: Double)]) -> Double {
        altitude(at: points[0].distance + hill.footMeters, points)
    }

    private static func roundedFoot(_ hill: CourseHill) -> Double {
        (hill.footMeters / C.hillFootRoundingMeters).rounded() * C.hillFootRoundingMeters
    }

    private static func climbGrade(_ points: [(distance: Double, altitude: Double)], from foot: Double, to top: Double) -> Double? {
        let origin = points[0].distance
        let meters = abs(top - foot)
        let direction = top > foot ? 1.0 : -1.0
        let count = max(Int((meters / C.sampleMeters).rounded()), 1)
        let step = meters / Double(count)
        let altitudes = (0...count).map { altitude(at: origin + foot + direction * Double($0) * step, points) }
        let climbsAllTheWay = zip(altitudes, altitudes.dropFirst()).allSatisfy { ($1 - $0) / step > C.climbGrade }
        let grade = (altitudes[count] - altitudes[0]) / meters
        guard climbsAllTheWay, grade >= C.hillIdealGrade.lowerBound - C.gradeTolerance, grade <= C.hillMaximumGrade + C.gradeTolerance else {
            return nil
        }
        return grade
    }
}
