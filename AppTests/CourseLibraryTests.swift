import Foundation
import GarminAPI
import Insights
import Metrics
import Testing
import TrainingCore
@testable import trAIning

@Suite struct CourseLibraryTests {
    private let saturday = Day(iso: "2026-12-05")!
    private let tuesday = Day(iso: "2026-12-01")!

    private func course(_ id: String, meters: Double = 10_000, climb: Double = 0.03) -> SavedCourse {
        let points = (0...100).map { index -> CoursePoint in
            let fraction = Double(index) / 100
            let altitude = fraction < 0.5 ? 10 + fraction * meters * climb : 10 + (1 - fraction) * meters * climb
            return CoursePoint(lat: -23 + fraction * meters / 111_000, lon: -46, alt: altitude)
        }
        return SavedCourse(id: id, name: id.capitalized, garminCourseId: nil, origin: .garmin, kind: .loop, meters: meters, gain: 63, points: points)
    }

    private func workout(_ kind: TrainerDayKind, day: Day, meters: Double = 20_000, variant: TrainerVariant? = nil) -> TrainerWorkout {
        TrainerWorkout(
            day: day, kind: kind, title: "Treino", totalMeters: meters,
            steps: [TrainerStep(kind: .steady, meters: meters, paceLow: 290, paceHigh: 304)], rationale: "r", variant: variant
        )
    }

    private var library: CourseLibrary {
        CourseLibrary(
            courses: [course("orla"), course("parque", meters: 5_000)],
            typeBindings: [.long: "orla", .easy: "orla"],
            dayBindings: [CourseDayBinding(weekday: 2, type: .easy, courseId: "parque")]
        )
    }

    @Test func libraryDocumentRoundTripsThroughJSON() throws {
        let document = CourseLibraryDocument(library: library, updatedAt: Date(timeIntervalSince1970: 1_000))

        let decoded = try JSONDecoder().decode(CourseLibraryDocument.self, from: JSONEncoder().encode(document))

        #expect(decoded == document)
    }

    @Test func planEncodesCourseOverridesOnlyWhenPresent() throws {
        var plan = TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Base"), structure: [6: .long],
            paces: TrainerPaces(easy: 330, long: 320, threshold: 260, vo2max: 240), weeks: [], workouts: [], versions: []
        )
        let empty = String(decoding: try JSONEncoder().encode(plan), as: UTF8.self)
        plan.courseOverrides = [saturday: .course("orla"), tuesday: CourseChoice.none]

        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(plan))

        #expect(!empty.contains("courseOverrides"))
        #expect(decoded.courseOverrides == plan.courseOverrides)
    }

    @Test func typeBindingResolvesWithLaps() {
        let resolved = CourseResolver.resolve(workout(.long, day: saturday), library: library, overrides: [:])

        #expect(resolved?.course.id == "orla")
        #expect(resolved?.source == .type(.long))
        #expect(resolved?.laps == 2)
    }

    @Test func dayBindingWinsOverTypeBinding() {
        let resolved = CourseResolver.resolve(workout(.easy, day: tuesday, meters: 8_000), library: library, overrides: [:])

        #expect(resolved?.course.id == "parque")
        #expect(resolved?.laps == 2)
        if case .day(let binding) = resolved?.source { #expect(binding.weekday == 2) } else { Issue.record("fonte errada") }
    }

    @Test func overrideWinsAndNoneClearsTheCourse() {
        let easy = workout(.easy, day: tuesday, meters: 8_000)

        let chosen = CourseResolver.resolve(easy, library: library, overrides: [tuesday: .course("orla")])
        let cleared = CourseResolver.resolve(easy, library: library, overrides: [tuesday: CourseChoice.none])

        #expect(chosen?.course.id == "orla")
        #expect(chosen?.source == .override)
        #expect(cleared == nil)
    }

    @Test func raceAndOffNeverGetACourse() {
        var all = library
        all.typeBindings = Dictionary(uniqueKeysWithValues: CourseWorkoutType.allCases.map { ($0, "orla") })

        #expect(CourseResolver.resolve(workout(.race, day: saturday), library: all, overrides: [saturday: .course("orla")]) == nil)
        #expect(CourseResolver.resolve(workout(.off, day: saturday), library: all, overrides: [:]) == nil)
    }

    @Test func mediumLongHasItsOwnType() {
        #expect(CourseResolver.type(of: workout(.easy, day: tuesday, variant: .mediumLong)) == .mediumLong)
        #expect(CourseResolver.type(of: workout(.easy, day: tuesday)) == .easy)
    }

    @Test func coursedWorkoutKeepsDistanceAndMarksSegments() {
        let long = workout(.long, day: saturday)
        let resolved = CourseResolver.resolve(long, library: library, overrides: [:])

        let coursed = CourseResolver.coursed(long, resolved)

        #expect(coursed.steps.count > 1)
        #expect(coursed.steps.allSatisfy { $0.course != nil })
        #expect(abs(coursed.steps.reduce(0) { $0 + $1.meters } - 20_000) < 1)
        #expect(coursed.steps.contains { $0.course?.kind == .climb && ($0.paceLow ?? 0) > 290 })
    }

    @Test func structureOpensFirstLapAndSummarizesRepeatedOnes() {
        let long = workout(.long, day: saturday)
        let coursed = CourseResolver.coursed(long, CourseResolver.resolve(long, library: library, overrides: [:]))

        let rows = CourseStructure.rows(coursed, kind: .loop, bands: [])
        let headers = rows.filter(\.isHeader).map(\.title)

        #expect(headers.count == 2)
        #expect(headers[0].hasPrefix("Volta 1 de 2 ·"))
        #expect(headers[1] == "Volta 2 de 2 · mesmos alvos")
        #expect(rows.contains { $0.title.contains("subida") && $0.course == .climb })
    }

    @Test func reducedKeepsAtMostFiveHundredPoints() {
        let points = GarminCourses.measured((0..<2_000).map { (-23 + Double($0) * 0.00001, -46, 10) })

        let reduced = CourseResolver.reduced(points)

        #expect(reduced.count == CourseLibraryConstants.maximumPoints)
        #expect(reduced.first?.lat == points.first?.latitude)
        #expect(reduced.last?.lat == points.last?.latitude)
    }

    @Test func storeSavesAndMergesNewerRemote() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "course-library-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CourseLibraryStore(url: url, stamps: nil)
        try store.save(library, at: Date(timeIntervalSince1970: 1_000))

        let older = CourseLibraryDocument(library: CourseLibrary(), updatedAt: Date(timeIntervalSince1970: 500))
        let newer = CourseLibraryDocument(library: CourseLibrary(courses: [course("lago")]), updatedAt: Date(timeIntervalSince1970: 2_000))

        #expect(store.merge(remote: older) == false)
        #expect(store.library() == library)
        #expect(store.merge(remote: newer))
        #expect(store.library().courses.map(\.id) == ["lago"])
    }
}
