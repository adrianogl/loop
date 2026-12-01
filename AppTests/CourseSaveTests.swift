import Foundation
import GarminAPI
import Metrics
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import trAIning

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
        #expect(library.typeBindings[.easy] == "lago")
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
