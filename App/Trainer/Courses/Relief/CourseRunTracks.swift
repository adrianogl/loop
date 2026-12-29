import FITReader
import Foundation
import GarminAPI
import LoopCore
import Metrics
import Storage
import SwiftData
import WorkoutAnalysis

enum CourseRunTracks {
    private typealias C = CourseAltitudeSourceConstants

    static func recent(near path: [GarminCoursePoint], container: ModelContainer, now: Date = .now) async -> [[GarminCoursePoint]] {
        let refined = CourseAltitudeSource.refined(path, every: C.matchMeters)
        guard refined.count > 1 else { return [] }
        let context = ModelContext(container)
        let oldest = now.addingTimeInterval(-C.candidateAge)
        let descriptor = FetchDescriptor<ActivityRecord>(
            predicate: #Predicate { $0.start >= oldest }, sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        let runs = ((try? context.fetch(descriptor)) ?? []).filter { ActivityTypeKey.isRun($0.typeKey) }
        return runs.compactMap { run in
            guard !Task.isCancelled, mayCover(refined, route: run.routeData) else { return nil }
            let track = track(SampleStore.samples(run))
            return track.count > 1 ? track : nil
        }
    }

    private static func mayCover(_ path: [CoursePathPoint], route: Data?) -> Bool {
        guard let route = route.flatMap({ try? JSONDecoder().decode([Coordinate].self, from: $0) }), !route.isEmpty else { return true }
        return CourseTrackAltitude.mayCover(path, track: route.map { RoutePoint(lat: $0.lat, lon: $0.lon) })
    }

    private static func track(_ samples: [FITSample]) -> [GarminCoursePoint] {
        GarminCourses.measured(samples.compactMap { sample in
            guard let lat = sample.lat, let lon = sample.lon, lat.isFinite, lon.isFinite, lat != 0 || lon != 0 else { return nil }
            return (lat, lon, sample.altitude)
        })
    }
}
