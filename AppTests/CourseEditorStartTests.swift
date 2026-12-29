import FITReader
import Foundation
import Storage
import SwiftData
import Testing
@testable import loop

@Suite struct CourseEditorStartTests {
    private func container(_ runs: [(type: String, daysAgo: Double, route: [Coordinate]?)]) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        for (index, run) in runs.enumerated() {
            let record = ActivityRecord(
                activityId: Int64(index + 1), typeKey: run.type, name: "Corrida", start: Date.now.addingTimeInterval(-run.daysAgo * 86_400), distance: 1_000, duration: 300
            )
            record.routeData = try run.route.map { try JSONEncoder().encode($0) }
            context.insert(record)
        }
        try context.save()
        return container
    }

    private func course(_ id: String, lat: Double) -> SavedCourse {
        SavedCourse(id: id, name: id, garminCourseId: nil, origin: .appOnly, kind: .loop, meters: 1_000, gain: 0, points: [CoursePoint(lat: lat, lon: 1, alt: nil)])
    }

    @Test func opensAtTheLatestRunWithGPS() async throws {
        let container = try container([
            ("running", 3, [Coordinate(lat: 3, lon: 3)]),
            ("cycling", 0, [Coordinate(lat: 9, lon: 9)]),
            ("running", 1, nil),
            ("running", 2, [Coordinate(lat: 0, lon: 0), Coordinate(lat: 2, lon: 2)]),
        ])

        #expect(await CourseEditorStart.find(container: container, courses: [course("a", lat: 5)]) == Coordinate(lat: 2, lon: 2))
    }

    @Test func opensAtTheLatestCourseWithoutRuns() async throws {
        let container = try container([("running", 1, nil)])

        #expect(await CourseEditorStart.find(container: container, courses: [course("a", lat: 5), course("b", lat: 6)]) == Coordinate(lat: 6, lon: 1))
    }

    @Test func hasNoStartWithoutRunsAndCourses() async throws {
        #expect(await CourseEditorStart.find(container: try container([]), courses: []) == nil)
    }
}
