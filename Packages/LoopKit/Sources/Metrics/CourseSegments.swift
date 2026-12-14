import Foundation

private typealias C = CourseSegmentsConstants

public enum CourseSegments {
    public static func segments(
        profile: [(distance: Double, altitude: Double)], kind: CourseKind, meters: Double,
        minimumMeters: Double = CourseSegmentsConstants.minimumSegmentMeters
    ) -> [CourseSegment] {
        let points = profile.sorted { $0.distance < $1.distance }
        guard let first = points.first, let last = points.last, last.distance > first.distance, meters > 0 else { return [] }
        let legMeters = last.distance - first.distance
        let base = legSegments(points, minimumMeters: minimumMeters)
        var result: [CourseSegment] = []
        var lap = 0
        var start = 0.0
        while start < meters {
            let mirrored = kind == .outAndBack && lap % 2 == 1
            let leg = mirrored ? base.reversed().map { piece in
                CourseSegment(startMeters: legMeters - piece.endMeters, meters: piece.meters, grade: -piece.grade, kind: kindOf(-piece.grade), lap: 0)
            } : base
            for piece in leg {
                let pieceStart = start + piece.startMeters
                guard pieceStart < meters else { break }
                let length = min(piece.meters, meters - pieceStart)
                result.append(CourseSegment(startMeters: pieceStart, meters: length, grade: piece.grade, kind: piece.kind, lap: lap))
            }
            start += legMeters
            lap += 1
        }
        return absorbedTail(result, minimumMeters: minimumMeters)
    }

    public static func band(low: Double, high: Double, segment: CourseSegment) -> CoursePaceBand {
        let shift = paceShift(center: (low + high) / 2, segment: segment)
        return CoursePaceBand(low: low + shift, high: high + shift)
    }

    public static func paceShift(center: Double, segment: CourseSegment) -> Double {
        guard segment.kind != .flat else { return 0 }
        let grade = min(max(segment.grade, C.minettiGradeRange.lowerBound), C.minettiGradeRange.upperBound)
        let shift = center * (minettiCost(grade: grade) / minettiCost(grade: 0) - 1) * C.minettiDamping
        return min(max(shift, C.maximumSpeedup), C.maximumSlowdown)
    }

    public static func paceShift(center: Double, from start: Double, meters: Double, segments: [CourseSegment]) -> Double {
        guard meters > 0 else { return segment(at: start, segments).map { paceShift(center: center, segment: $0) } ?? 0 }
        let end = start + meters
        let weighted = segments.reduce(0.0) { total, segment in
            let overlap = min(end, segment.endMeters) - max(start, segment.startMeters)
            return overlap > 0 ? total + overlap * paceShift(center: center, segment: segment) : total
        }
        return weighted / meters
    }

    public static func segment(at meters: Double, _ segments: [CourseSegment]) -> CourseSegment? {
        segments.first { meters < $0.endMeters } ?? segments.last
    }

    public static func predictedSeconds(segments: [CourseSegment], pace: Double) -> Double {
        segments.reduce(0.0) { $0 + $1.meters / C.metersPerKilometer * (pace + paceShift(center: pace, segment: $1)) }
    }

    static func kindOf(_ grade: Double) -> CourseSegmentKind {
        if grade > C.climbGrade { return .climb }
        if grade < -C.climbGrade { return .descent }
        return .flat
    }

    static func legSegments(_ points: [(distance: Double, altitude: Double)], minimumMeters: Double) -> [CourseSegment] {
        let origin = points[0].distance
        let length = points[points.count - 1].distance - origin
        let count = max(Int((length / C.sampleMeters).rounded()), 1)
        let step = length / Double(count)
        var pieces = (0..<count).map { index -> CourseSegment in
            let start = Double(index) * step
            return piece(points, origin: origin, start: start, meters: step)
        }
        pieces = fused(pieces, points: points, origin: origin)
        while pieces.count > 1, let shortest = pieces.indices.filter({ pieces[$0].meters < minimumMeters }).min(by: { pieces[$0].meters < pieces[$1].meters }) {
            let neighbor = closestNeighbor(shortest, in: pieces)
            let lower = min(shortest, neighbor)
            let start = pieces[lower].startMeters
            let meters = pieces[lower].meters + pieces[lower + 1].meters
            pieces.replaceSubrange(lower...lower + 1, with: [piece(points, origin: origin, start: start, meters: meters)])
            pieces = fused(pieces, points: points, origin: origin)
        }
        return pieces
    }

    private static func closestNeighbor(_ index: Int, in pieces: [CourseSegment]) -> Int {
        guard index > 0 else { return index + 1 }
        guard index < pieces.count - 1 else { return index - 1 }
        let grade = pieces[index].grade
        return abs(pieces[index - 1].grade - grade) <= abs(pieces[index + 1].grade - grade) ? index - 1 : index + 1
    }

    private static func fused(_ pieces: [CourseSegment], points: [(distance: Double, altitude: Double)], origin: Double) -> [CourseSegment] {
        var result: [CourseSegment] = []
        for next in pieces {
            if let last = result.last, last.kind == next.kind {
                result[result.count - 1] = piece(points, origin: origin, start: last.startMeters, meters: last.meters + next.meters)
            } else {
                result.append(next)
            }
        }
        return result
    }

    private static func piece(_ points: [(distance: Double, altitude: Double)], origin: Double, start: Double, meters: Double) -> CourseSegment {
        let grade = (altitude(at: origin + start + meters, points) - altitude(at: origin + start, points)) / meters
        return CourseSegment(startMeters: start, meters: meters, grade: grade, kind: kindOf(grade), lap: 0)
    }

    private static func absorbedTail(_ segments: [CourseSegment], minimumMeters: Double) -> [CourseSegment] {
        guard segments.count > 1, let tail = segments.last, tail.meters < minimumMeters else { return segments }
        let previous = segments[segments.count - 2]
        let meters = previous.meters + tail.meters
        let grade = (previous.grade * previous.meters + tail.grade * tail.meters) / meters
        return segments.dropLast(2) + [CourseSegment(startMeters: previous.startMeters, meters: meters, grade: grade, kind: previous.kind, lap: previous.lap)]
    }

    private static func altitude(at distance: Double, _ points: [(distance: Double, altitude: Double)]) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if distance <= first.distance { return first.altitude }
        if distance >= last.distance { return last.altitude }
        var low = 0
        var high = points.count - 1
        while high - low > 1 {
            let middle = (low + high) / 2
            if points[middle].distance < distance { low = middle } else { high = middle }
        }
        let a = points[low]
        let b = points[high]
        guard b.distance > a.distance else { return b.altitude }
        return a.altitude + (b.altitude - a.altitude) * (distance - a.distance) / (b.distance - a.distance)
    }
}
