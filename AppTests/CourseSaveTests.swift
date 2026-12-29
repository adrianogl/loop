import FITReader
import Foundation
import GarminAPI
import Metrics
import Storage
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

private struct CreateFailed: Error {}

@Suite struct CourseSaveTests {
    private let latitude = -23.0
    private let side = 650.0

    private func offset(north: Double, east: Double) -> (latitude: Double, longitude: Double, altitude: Double?) {
        let lat = latitude + north / 111_000
        let lon = -46.0 + east / (111_000 * cos(latitude * .pi / 180))
        return (lat, lon, 800 + north / 50)
    }

    private func line(from: (Double, Double), to: (Double, Double)) -> [(latitude: Double, longitude: Double, altitude: Double?)] {
        let length = hypot(to.0 - from.0, to.1 - from.1)
        let count = Int(length / 10)
        return (0..<count).map { index in
            let fraction = Double(index) / Double(count)
            return offset(north: from.0 + (to.0 - from.0) * fraction, east: from.1 + (to.1 - from.1) * fraction)
        }
    }

    private var loop: [(latitude: Double, longitude: Double, altitude: Double?)] {
        line(from: (0, 0), to: (side, 0)) + line(from: (side, 0), to: (side, side)) + line(from: (side, side), to: (0, side)) + line(from: (0, side), to: (0, 0))
    }

    private var activity: [GarminCoursePoint] {
        let approach = line(from: (-500, -400), to: (0, 0))
        return CourseSave.track(approach + loop + loop + loop + [offset(north: 0, east: 0)])
    }

    private func course(_ id: String, origin: CourseOrigin, points: [(latitude: Double, longitude: Double, altitude: Double?)]) -> SavedCourse {
        CourseResolver.saved(id: id, name: id.capitalized, garminCourseId: origin == .garmin ? 1 : nil, origin: origin, points: GarminCourses.measured(points), gain: nil)
    }

    @Test func detectsLapsAndLeavesTheApproachOut() {
        let options = CourseSave.options(track: activity)

        #expect(options.lapCount == 3)
        #expect(options.approach != nil)
        #expect(abs((options.lap?.last?.distance ?? 0) - 4 * side) < 60)
        #expect(options.defaultSpan == .lap)
        #expect(CourseSave.draft(options).kind == .loop)
        #expect(CourseSave.points(options, span: .whole).count == options.track.count)
    }

    @Test func straightRunHasOnlyTheWholeActivity() {
        let options = CourseSave.options(track: CourseSave.track(line(from: (0, 0), to: (3_000, 0))))

        #expect(options.lap == nil)
        #expect(options.defaultSpan == .whole)
        #expect(CourseSave.draft(options).kind == .outAndBack)
    }

    @Test func garminSuccessKeepsTheCourseId() async {
        let options = CourseSave.options(track: activity)
        var draft = CourseSave.draft(options)
        draft.name = " Lago "
        let result = await CourseSave.save(draft, options: options, id: "lago") { name, points in
            guard points.count > 1, points.count <= CourseLibraryConstants.maximumPoints else { throw CreateFailed() }
            return GarminCourseSummary(id: 42, name: name, meters: points.last?.distance, elevationGain: nil)
        }

        #expect(result.course.garminCourseId == 42)
        #expect(result.course.origin == .garmin)
        #expect(result.course.name == "Lago")
        #expect(result.course.kind == .loop)
        #expect(abs(result.course.meters - 4 * side) < 60)
    }

    @Test func garminFailureOrNoAccountFallsBackToAppOnly() async {
        let options = CourseSave.options(track: activity)
        var draft = CourseSave.draft(options)
        draft.name = "Lago"
        draft.span = .whole

        let failed = await CourseSave.save(draft, options: options) { _, _ in throw CreateFailed() }
        let offline = await CourseSave.save(draft, options: options, create: nil)

        guard case .appOnly(let course) = failed else { Issue.record("esperava só no app"); return }
        #expect(course.garminCourseId == nil)
        #expect(abs(course.meters - (options.track.last?.distance ?? 0)) < 1)
        #expect(offline.course.origin == .appOnly)
        #expect(!CourseSave.gpx(course).data.isEmpty)
        #expect(CourseSave.gpx(course).name == "Lago")
    }

    @Test func addedCourseCanBindToAWorkoutType() {
        let saved = course("lago", origin: .appOnly, points: loop)

        let library = CourseSave.added(saved, binding: .easy, to: CourseLibrary())

        #expect(library.courses == [saved])
        #expect(library.typeBindings[.easy] == ["lago"])
    }

    @Test func addedCourseJoinsTheOnesAlreadyBoundToTheType() {
        let first = course("parque", origin: .garmin, points: loop)
        let saved = course("lago", origin: .appOnly, points: loop)
        let bound = CourseLibrary(courses: [first], typeBindings: [.easy: ["parque"], .long: ["parque"]])

        let library = CourseSave.added(saved, binding: .easy, to: bound)

        #expect(library.typeBindings[.easy] == ["parque", "lago"])
        #expect(library.typeBindings[.long] == ["parque"])
    }

    @Test func activityOnAKnownLoopMatchesTheLibrary() {
        let library = CourseLibrary(courses: [course("lago", origin: .garmin, points: loop)])
        let elsewhere = CourseSave.track(line(from: (5_000, 5_000), to: (8_000, 5_000)))

        #expect(CourseSave.matching(activity, library: library)?.id == "lago")
        #expect(CourseSave.matching(elsewhere, library: library) == nil)
    }

    @Test func appOnlyCourseJoinsTheMatchingGarminCourse() {
        let appOnly = course("lago", origin: .appOnly, points: loop)
        let summaries = [
            GarminCourseSummary(id: 7, name: "Lago", meters: 4 * side, elevationGain: nil),
            GarminCourseSummary(id: 8, name: "Longe", meters: 10_000, elevationGain: nil),
            GarminCourseSummary(id: 9, name: "Usado", meters: 4 * side, elevationGain: nil),
        ]

        let candidates = CourseSave.joinCandidates(appOnly, summaries: summaries, taken: [9])
        let library = CourseSave.joined(CourseLibrary(courses: [appOnly]), courseId: "lago", garminCourseId: 7)

        #expect(candidates.map(\.id) == [7])
        #expect(CourseSave.joins(appOnly, garmin: GarminCourses.measured(loop)))
        #expect(!CourseSave.joins(appOnly, garmin: GarminCourses.measured(line(from: (5_000, 0), to: (8_000, 0)))))
        #expect(library.courses.first?.garminCourseId == 7)
        #expect(library.courses.first?.origin == .garmin)
        #expect(CourseSave.joined(library, courseId: "lago", garminCourseId: 8) == library)
    }

    @Test func drawnCourseKeepsLengthClimbAndMarksInTheStoredPoints() throws {
        let radius = 3_000.0
        let drawn = GarminCourses.measured((0...3_000).map { index in
            let angle = pow(Double(index) / 3_000, 3) * 2 * .pi
            let bend = radius + 150 * sin(angle * 12)
            let place = offset(north: bend * sin(angle), east: bend * cos(angle))
            return (place.latitude, place.longitude, 700 + 25 * sin(angle * 5))
        })
        let total = try #require(drawn.last?.distance)
        let marks = [1_500, 2_750].map { CourseMark(id: "\($0)", kind: .water, meters: drawn[$0].distance, lat: drawn[$0].latitude, lon: drawn[$0].longitude) }

        let saved = CourseSave.drawn(drawn, name: "Volta", kind: .loop, marks: marks)
        let measured = CourseResolver.measured(saved)

        #expect(total > 19_000)
        #expect(saved.points.count == CourseLibraryConstants.maximumPoints)
        #expect(abs(saved.meters - total) <= total * 0.001)
        #expect(saved.meters == measured.last?.distance)
        let plane = CoursePlane(measured)
        #expect(drawn.allSatisfy { point in plane.nearest(to: Coordinate(lat: point.latitude, lon: point.longitude)).map { $0.offset < 1 } == true })
        #expect(abs(saved.gain - CourseResolver.climbed(measured)) < 3)
        #expect(saved.points.first?.lat == drawn.first?.latitude)
        #expect(saved.points.last?.lon == drawn.last?.longitude)
        #expect(saved.marks.map(\.id) == ["1500", "2750"])
        #expect(zip(saved.marks, marks).allSatisfy { abs($0.meters - $1.meters) < 20 })
        #expect(saved.marks.allSatisfy { mark in plane.nearest(to: CourseMarks.coordinate(mark)).map { $0.offset < 0.1 } == true })
    }

    @MainActor
    private func library(_ course: SavedCourse) throws -> TrainerModel {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("percursos-\(UUID())")
        let store = CourseLibraryStore(url: folder.appendingPathComponent("cursos.json"), stamps: nil)
        try store.save(CourseLibrary(courses: [course], typeBindings: [.easy: [course.id]]))
        return TrainerModel(
            container: try TrainingSchema.container(inMemory: true), store: TrainerStore(url: folder.appendingPathComponent("plano.json")),
            courseLibraryStore: store
        )
    }

    private var flat: SavedCourse {
        var course = course("lago", origin: .garmin, points: loop.map { ($0.latitude, $0.longitude, nil) })
        course.marks = CourseMarks.stored(
            [CourseMark(id: "agua", kind: .water, meters: 325, lat: offset(north: 325, east: 0).latitude, lon: -46)], on: CourseResolver.measured(course), kind: .loop
        )
        return course
    }

    @MainActor
    @Test func missingAltitudeIsFilledWithoutLosingTheRest() async throws {
        let model = try library(flat)

        await model.fillAltitude(of: "lago", using: FakeCourseElevation())

        let filled = try #require(model.courseLibrary.course("lago"))
        #expect(CourseResolver.hasAltitude(filled))
        #expect(filled.gain > 20)
        #expect(filled.garminCourseId == 1)
        #expect(filled.origin == .garmin)
        #expect(filled.name == "Lago")
        #expect(filled.marks.map(\.id) == ["agua"])
        #expect(abs(filled.meters - flat.meters) < 1)
        #expect(model.courseLibrary.typeBindings[.easy] == ["lago"])
    }

    @MainActor
    @Test(.timeLimit(.minutes(1))) func lateAltitudeDoesNotBringBackOrOverwriteACourse() async throws {
        let model = try library(flat)
        let elevation = FakeCourseElevation()
        elevation.heldCalls = [0, 1]
        let renamed = Task { await model.fillAltitude(of: "lago", using: elevation) }
        await elevation.waitForCall(0)
        var edited = flat
        edited.name = "Outro"
        edited.points.removeLast()
        model.updateCourse(edited)
        elevation.release(0)
        await renamed.value
        #expect(model.courseLibrary.course("lago") == edited)

        let removed = Task { await model.fillAltitude(of: "lago", using: elevation) }
        await elevation.waitForCall(1)
        model.removeCourse("lago")
        elevation.release(1)
        await removed.value
        #expect(model.courseLibrary.courses.isEmpty)
    }

    @MainActor
    @Test(.timeLimit(.minutes(1))) func courseRenamedDuringTheRetryKeepsTheNameAndGetsTheAltitude() async throws {
        let model = try library(flat)
        let elevation = FakeCourseElevation()
        elevation.heldCalls = [0]
        let retry = Task { await model.fillAltitude(of: "lago", using: elevation) }
        await elevation.waitForCall(0)
        var renamed = flat
        renamed.name = "Outro"
        model.updateCourse(renamed)

        elevation.release(0)
        await retry.value

        let filled = try #require(model.courseLibrary.course("lago"))
        #expect(filled.name == "Outro")
        #expect(CourseResolver.hasAltitude(filled))
    }

    @Test func courseWithoutAltitudeShowsNoClimb() {
        #expect(CourseText.summary(flat) == "Volta · 2,5 km")
        #expect(CourseResolver.knownGain(flat) == nil)
    }

    @Test func coursedRunReachesTheActivityOfThatDay() throws {
        let defaults = try #require(UserDefaults(suiteName: "coursed-\(UUID())"))
        let store = CoursedRunStore(defaults: defaults)
        let run = WorkoutDetailFixtures.run(id: 1, meters: 10_000, workoutName: "Longão 10 km")
        let day = WorkoutAnalysisContext.day(run)
        let targets = CourseAdjustment(targets: [CourseTarget(startMeters: 0, meters: 10_000, terrain: .flat, grade: 0, lap: 0, paceShift: 0)])
        let record = TrainerSentRecord(workoutId: 5, signature: "s", day: day.iso, kind: .run, title: "Longão 10 km", courseId: "orla", courseTargets: targets)

        store.absorb(["run|" + day.iso: record])
        store.absorb([:])
        let other = WorkoutDetailFixtures.run(id: 2, daysAgo: -0.01, meters: 5_000, workoutName: "Rodagem 5 km")

        #expect(CoursedRunStore.byActivity([other, run], runs: store.all()) == [1: CoursedRun(title: "Longão 10 km", courseId: "orla", targets: targets)])
        var plain = record
        plain.courseId = nil
        store.absorb(["run|" + day.iso: plain])
        #expect(store.all()[day] == nil)
    }
}
