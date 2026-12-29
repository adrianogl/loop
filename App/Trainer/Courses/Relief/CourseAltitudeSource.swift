import Foundation
import GarminAPI
import Metrics

enum CourseAltitudeSource {
    private typealias C = CourseAltitudeSourceConstants

    static func altitudes(_ path: [GarminCoursePoint], runs: [[GarminCoursePoint]], store: ReliefStore) async -> [GarminCoursePoint]? {
        if let recorded = recorded(path, runs: runs) { return recorded }
        guard !Task.isCancelled else { return nil }
        return await relief(path, store: store)
    }

    static func recorded(_ path: [GarminCoursePoint], runs: [[GarminCoursePoint]]) -> [GarminCoursePoint]? {
        let refined = refined(path, every: C.matchMeters)
        guard refined.count > 1 else { return nil }
        var best: CourseTrackMatch?
        for run in runs {
            guard !Task.isCancelled else { return nil }
            guard let match = CourseTrackAltitude.match(refined, run: run.map(routePoint)), CourseTrackAltitude.isEnough(match.coverage),
                  match.coverage > best?.coverage ?? 0 else { continue }
            best = match
        }
        guard let best else { return nil }
        let known = zip(refined, best.altitudes).compactMap { point, altitude in
            altitude.map { CourseAltitudeSample(meters: point.meters, altitude: $0) }
        }
        return points(path) { nearest(to: $0, in: known) }
    }

    static func relief(_ path: [GarminCoursePoint], store: ReliefStore) async -> [GarminCoursePoint]? {
        let samples = refined(path, every: C.sampleMeters).filter(\.isSample)
        guard samples.count > 1 else { return nil }
        let neighbors = samples.map { ReliefTile.neighbors(lat: $0.lat, lon: $0.lon) }
        guard neighbors.allSatisfy({ !$0.isEmpty }),
              let images = await store.images(for: Set(neighbors.joined().map(\.tile))), !Task.isCancelled else { return nil }
        let raw = neighbors.map { pixels in
            pixels.reduce(0) { $0 + $1.weight * (images[$1.tile]?.meters(column: $1.column, row: $1.row) ?? 0) }
        }
        let profile = zip(samples, ReliefFilter.filtered(raw)).map { CourseAltitudeSample(meters: $0.meters, altitude: $1) }
        return points(path) { interpolated(at: $0, in: profile) }
    }

    static func refined(_ path: [GarminCoursePoint], every step: Double) -> [CoursePathPoint] {
        CoursePath.refined(path.map { CoursePathPoint(lat: $0.latitude, lon: $0.longitude, meters: $0.distance) }, every: step)
    }

    static func routePoint(_ point: GarminCoursePoint) -> RoutePoint {
        RoutePoint(lat: point.latitude, lon: point.longitude, altitude: point.altitude)
    }

    private static func points(_ path: [GarminCoursePoint], altitude: (Double) -> Double?) -> [GarminCoursePoint] {
        refined(path, every: C.sampleMeters).map {
            GarminCoursePoint(latitude: $0.lat, longitude: $0.lon, altitude: altitude($0.meters), distance: $0.meters)
        }
    }

    private static func nearest(to meters: Double, in known: [CourseAltitudeSample]) -> Double? {
        let next = firstIndex(from: meters, in: known)
        guard next > 0 else { return known.first?.altitude }
        guard next < known.count else { return known.last?.altitude }
        let isNextCloser = known[next].meters - meters < meters - known[next - 1].meters
        return known[isNextCloser ? next : next - 1].altitude
    }

    private static func interpolated(at meters: Double, in profile: [CourseAltitudeSample]) -> Double? {
        let next = firstIndex(from: meters, in: profile)
        guard next > 0 else { return profile.first?.altitude }
        guard next < profile.count else { return profile.last?.altitude }
        let start = profile[next - 1]
        let end = profile[next]
        return start.altitude + (meters - start.meters) / (end.meters - start.meters) * (end.altitude - start.altitude)
    }

    private static func firstIndex(from meters: Double, in samples: [CourseAltitudeSample]) -> Int {
        var low = 0
        var high = samples.count
        while low < high {
            let middle = (low + high) / 2
            if samples[middle].meters < meters { low = middle + 1 } else { high = middle }
        }
        return low
    }
}
