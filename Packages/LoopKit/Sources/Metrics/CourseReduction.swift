public enum CourseReduction {
    public static func indices(_ points: [RoutePoint], limit: Int) -> [Int] {
        guard points.count > limit, limit > 1, let origin = points.first else { return Array(points.indices) }
        let projection = PlaneProjection(lat: origin.lat, lon: origin.lon)
        let vertices = vertices(points, projection: projection)
        var kept = [0, points.count - 1]
        var pending = [widest(in: vertices, from: 0, to: points.count - 1)].compactMap { $0 }
        while kept.count < limit, let next = pending.indices.max(by: { pending[$0].error < pending[$1].error }) {
            let gap = pending.remove(at: next)
            kept.append(gap.index)
            pending += [
                widest(in: vertices, from: gap.start, to: gap.index), widest(in: vertices, from: gap.index, to: gap.end),
            ].compactMap { $0 }
        }
        return kept.sorted()
    }

    private static func vertices(_ points: [RoutePoint], projection: PlaneProjection) -> [CourseReductionVertex] {
        var meters = 0.0
        return points.indices.map { index in
            let point = points[index]
            if index > 0 { meters += haversine((points[index - 1].lat, points[index - 1].lon), (point.lat, point.lon)) }
            return CourseReductionVertex(place: projection.plane(lat: point.lat, lon: point.lon), altitude: point.altitude, meters: meters)
        }
    }

    private static func widest(in vertices: [CourseReductionVertex], from start: Int, to end: Int) -> CourseReductionGap? {
        guard end - start > 1 else { return nil }
        return (start + 1..<end)
            .map { CourseReductionGap(start: start, end: end, index: $0, error: vertices[$0].error(from: vertices[start], to: vertices[end])) }
            .max { $0.error < $1.error }
    }
}

private extension CourseReductionVertex {
    func error(from start: CourseReductionVertex, to end: CourseReductionVertex) -> Double {
        let span = end.meters - start.meters
        let fraction = span > 0 ? (meters - start.meters) / span : 0
        let east = start.place.x + fraction * (end.place.x - start.place.x) - place.x
        let north = start.place.y + fraction * (end.place.y - start.place.y) - place.y
        let flat = (east * east + north * north).squareRoot()
        guard let altitude, let from = start.altitude, let to = end.altitude else { return flat }
        return max(flat, abs(from + fraction * (to - from) - altitude))
    }
}
