public enum CoursePath {
    public static func refined(_ path: [CoursePathPoint], every step: Double) -> [CoursePathPoint] {
        guard step > 0, var previous = path.first else { return path }
        let tolerance = CoursePathConstants.sameSpotMeters
        var next = previous.meters
        var result: [CoursePathPoint] = []
        for (index, vertex) in path.enumerated() {
            while next < vertex.meters - tolerance {
                result.append(point(at: next, from: previous, to: vertex))
                next += step
            }
            let isOnGrid = next <= vertex.meters + tolerance
            if isOnGrid { next += step }
            result.append(CoursePathPoint(
                lat: vertex.lat, lon: vertex.lon, meters: vertex.meters, isSample: isOnGrid || index == path.count - 1
            ))
            previous = vertex
        }
        return result
    }

    private static func point(at meters: Double, from start: CoursePathPoint, to end: CoursePathPoint) -> CoursePathPoint {
        let fraction = (meters - start.meters) / (end.meters - start.meters)
        return CoursePathPoint(
            lat: start.lat + fraction * (end.lat - start.lat), lon: start.lon + fraction * (end.lon - start.lon), meters: meters, isSample: true
        )
    }
}
