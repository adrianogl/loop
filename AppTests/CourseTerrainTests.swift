import Foundation
import Insights
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct CourseTerrainTests {
    private typealias F = CourseTerrainFixtures

    private let hilly = F.course("Parque", meters: 9_500, grades: [(3_000, 4_500, 0.03), (4_500, 6_000, -0.03), (6_000, 7_500, 0.03), (7_500, 9_000, -0.03)])
    private let flat = F.course("Ciclovia", meters: 14_000)
    private let climb = F.course("Mirante", meters: 9_500, grades: [(1_200, 1_400, 0.05)])
    private let steep = F.course("Morro", meters: 9_500, grades: [(600, 800, 0.07)])

    private func resolve(_ workout: TrainerWorkout, _ courses: [SavedCourse], types: [CourseWorkoutType: [String]], overrides: [Day: CourseChoice] = [:]) -> ResolvedCourse? {
        CourseResolver.resolve(workout, library: CourseLibrary(courses: courses, typeBindings: types), overrides: overrides)
    }

    @Test func thresholdPrefersTheFlatCourseOverTheClosestSize() throws {
        let resolved = try #require(resolve(F.threshold, [hilly, flat], types: [.threshold: ["parque", "ciclovia"]]))

        #expect(resolved.course.id == "ciclovia")
        #expect(resolved.options == 2)
        #expect(resolved.fast.map(CourseFastText.value) == "plana")
        #expect(resolved.fast?.startMeters == 3_000)
        #expect(resolved.fast?.endMeters == 9_000)
    }

    @Test func tieOnTerrainGoesToTheClosestSize() {
        let near = F.course("Orla", meters: 9_000)

        #expect(resolve(F.threshold, [flat, near], types: [.threshold: ["ciclovia", "orla"]])?.course.id == "orla")
    }

    @Test func courseWithoutAltitudeLosesToOneThatCanBeMeasured() {
        let unknown = CourseRouteFixtures.course("Sem relevo", meters: 9_000, altitude: false)

        #expect(resolve(F.threshold, [unknown, hilly], types: [.threshold: ["sem relevo", "parque"]])?.course.id == "parque")
        #expect(resolve(F.threshold, [unknown], types: [.threshold: ["sem relevo"]])?.fast == nil)
    }

    @Test func unevenCourseSaysHowMuchOfTheFastPartIsUneven() throws {
        let resolved = try #require(resolve(F.threshold, [hilly], types: [.threshold: ["parque"]]))

        #expect(resolved.fast.map(CourseFastText.value)?.hasSuffix("km em subida ou descida") == true)
        #expect(resolved.fast?.isFlat == false)
    }

    @Test func hillsGoToTheCourseWithTheIdealHill() throws {
        let resolved = try #require(resolve(F.hills, [flat, steep, climb], types: [.hills: ["ciclovia", "morro", "mirante"]]))

        #expect(resolved.course.id == "mirante")
        #expect(CourseRouteText.headline(resolved) == "Vire no km 2,1 e volte até a subida.")
        #expect(CourseRouteText.detail(resolved) == "A subida começa a 1,2 km da largada. Faça as 8 ali. O treino termina no mesmo lugar.")
        #expect(resolved.hill.map { CourseHillText.value($0.hill) } == "200 m a 5%")
        #expect(CourseRouteText.caption(resolved) == "1 de 3 das subidas · 9,5 km")
        #expect(resolved.route.legs.last?.endMeters == 3_000)
    }

    @Test func steepHillIsUsedWithANote() throws {
        let resolved = try #require(resolve(F.hills, [steep], types: [.hills: ["morro"]]))

        #expect(resolved.hill.flatMap { CourseHillText.note($0.hill) } == CourseHillText.steepNote)
    }

    @Test func hillsWithoutAFittingCourseGoWithoutOneAndSayWhy() {
        let library = CourseLibrary(courses: [flat], typeBindings: [.hills: ["ciclovia"]])

        #expect(CourseResolver.resolve(F.hills, library: library, overrides: [:]) == nil)
        #expect(CourseResolver.lacksHill(F.hills, library: library, overrides: [:]))
        #expect(!CourseResolver.lacksHill(F.hills, library: library, overrides: [F.tuesday: .none]))
        #expect(!CourseResolver.lacksHill(F.hills, library: CourseLibrary(courses: [flat]), overrides: [:]))
    }

    @Test func hillWorkoutsWithoutTheirOwnBindingGetNoCourse() {
        let types: [CourseWorkoutType: [String]] = [.vo2max: ["mirante"], .easy: ["mirante"]]

        #expect(resolve(F.hills, [climb], types: types) == nil)
        #expect(resolve(F.hillRun, [climb], types: types) == nil)
        #expect(!CourseResolver.lacksHill(F.hills, library: CourseLibrary(courses: [climb], typeBindings: types), overrides: [:]))
    }

    @Test func hillWorkoutsDoNotTakeTheDayBindingOfAnotherType() {
        let library = CourseLibrary(courses: [climb], dayBindings: [
            CourseDayBinding(weekday: 2, type: .vo2max, courseIds: ["mirante"]), CourseDayBinding(weekday: 2, type: .easy, courseIds: ["mirante"]),
        ])

        #expect(CourseResolver.resolve(F.hills, library: library, overrides: [:]) == nil)
        #expect(CourseResolver.resolve(F.hillRun, library: library, overrides: [:]) == nil)
    }

    @Test func choiceOfTheDayWinsAndUsesItsHillWhenThereIsOne() {
        let types: [CourseWorkoutType: [String]] = [.hills: ["mirante"]]

        #expect(resolve(F.hills, [climb, steep], types: types, overrides: [F.tuesday: .course("morro")])?.hill?.hill.footMeters == 600)
        #expect(resolve(F.hills, [climb, flat], types: types, overrides: [F.tuesday: .course("ciclovia")])?.hill == nil)
        #expect(resolve(F.threshold, [hilly, flat], types: [.threshold: ["ciclovia"]], overrides: [F.tuesday: .course("parque")])?.course.id == "parque")
    }

    @Test func drawingShowsTheHillItsFootAndTheTurn() throws {
        let resolved = try #require(resolve(F.hills, [climb], types: [.hills: ["mirante"]]))
        let drawing = CourseRouteDrawing(resolved)

        #expect(drawing.hill.first?.distance == 1_200)
        #expect(drawing.hill.last?.distance == 1_400)
        #expect(drawing.stop?.distance == 1_200)
        #expect(drawing.turn?.distance == 2_100)
        #expect(drawing.used.last?.distance == 2_100)
        #expect(!drawing.rest.isEmpty)
        #expect(drawing.totalMeters == 3_000)
    }

    @Test func hillRepeatsHaveTheirOwnGroupInTheSteps() throws {
        let resolved = try #require(resolve(F.hills, [climb], types: [.hills: ["mirante"]]))
        let headers = CourseStructure.rows(CourseResolver.coursed(F.hills, resolved), route: resolved.route, bands: []).filter(\.isHeader).map(\.title)

        #expect(headers.last?.hasPrefix("Subidas · ") == true)
        #expect(headers.first?.hasPrefix("Ida · ") == true)
    }

    @Test func variantDecidesTheTypeOfTheCourse() {
        #expect(CourseResolver.type(of: F.hills) == .hills)
        #expect(CourseResolver.type(kind: .easy, variant: .hillSprints) == .hillRun)
        #expect(CourseResolver.type(kind: .vo2max, variant: .shortReps) == .vo2max)
    }

    @Test func newBindingsSurviveTheRoundTrip() throws {
        let library = CourseLibrary(courses: [climb], typeBindings: [.hills: ["mirante"], .hillRun: ["mirante"]])

        #expect(try JSONDecoder().decode(CourseLibrary.self, from: JSONEncoder().encode(library)) == library)
    }
}
