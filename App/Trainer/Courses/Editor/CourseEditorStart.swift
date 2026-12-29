import FITReader
import Foundation
import LoopCore
import Storage
import SwiftData

enum CourseEditorStart {
    static func find(container: ModelContainer, courses: [SavedCourse]) async -> Coordinate? {
        latestRun(container) ?? courses.last(where: { !$0.points.isEmpty })?.points.first.map { Coordinate(lat: $0.lat, lon: $0.lon) }
    }

    private static func latestRun(_ container: ModelContainer) -> Coordinate? {
        var descriptor = FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)])
        descriptor.fetchLimit = CourseEditorConstants.recentRunLimit
        let activities = (try? ModelContext(container).fetch(descriptor)) ?? []
        return activities.lazy.filter { ActivityTypeKey.isRun($0.typeKey) }.compactMap { origin($0.routeData) }.first
    }

    private static func origin(_ route: Data?) -> Coordinate? {
        guard let route, let points = try? JSONDecoder().decode([Coordinate].self, from: route) else { return nil }
        return points.first { $0.lat.isFinite && $0.lon.isFinite && ($0.lat != 0 || $0.lon != 0) }
    }
}
