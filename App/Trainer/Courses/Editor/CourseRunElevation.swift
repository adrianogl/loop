import GarminAPI
import SwiftData

struct CourseRunElevation: CourseElevating {
    let container: ModelContainer

    func elevation(of path: [GarminCoursePoint]) async -> [GarminCoursePoint]? {
        let runs = await CourseRunTracks.recent(near: path, container: container)
        guard !Task.isCancelled else { return nil }
        return await CourseAltitudeSource.altitudes(path, runs: runs, store: .shared)
    }
}
