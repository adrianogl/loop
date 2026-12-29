import FITReader
import Foundation
import GarminAPI
import Insights
import LoopCore
import MapKit
import Metrics
import Testing
@testable import loop

@Suite struct CourseMarksTests {
    private let metersPerDegree = 111_195.0

    private func coordinate(north: Double, east: Double = 0) -> Coordinate {
        Coordinate(lat: -10 + north / metersPerDegree, lon: -50 + east / (metersPerDegree * cos(-10 * .pi / 180)))
    }

    private func path(_ coordinates: [Coordinate]) -> [GarminCoursePoint] {
        GarminCourses.measured(coordinates.map { ($0.lat, $0.lon, nil) })
    }

    private var straight: [GarminCoursePoint] {
        path([coordinate(north: 0), coordinate(north: 200), coordinate(north: 400)])
    }

    private var spur: [GarminCoursePoint] {
        path([
            coordinate(north: 0), coordinate(north: 1_000), coordinate(north: 1_000, east: 900), coordinate(north: 1_000),
            coordinate(north: 1_000, east: -800), coordinate(north: 0, east: -800), coordinate(north: 0),
        ])
    }

    private var sampledSpur: [GarminCoursePoint] {
        let out = stride(from: 0.0, to: 900, by: 45).map(onSpur)
        let back = stride(from: 900.0, through: 0, by: -36).map(onSpur)
        return path([coordinate(north: 0)] + out + back + [coordinate(north: 1_000, east: -800), coordinate(north: 0, east: -800), coordinate(north: 0)])
    }

    private func onSpur(_ meters: Double) -> Coordinate {
        coordinate(north: 1_000 + meters * 0.6, east: meters * 0.8)
    }

    private var stem: [GarminCoursePoint] {
        path([
            coordinate(north: 0), coordinate(north: 1_000), coordinate(north: 2_000, east: 1_000), coordinate(north: 2_000, east: -1_000),
            coordinate(north: 1_000), coordinate(north: 0),
        ])
    }

    private func latitude(_ course: SavedCourse, at meters: Double) -> Double {
        let points = course.points
        return points[0].lat + (points[points.count - 1].lat - points[0].lat) * meters / course.meters
    }

    private func water(_ coordinate: Coordinate, meters: Double = 0) -> CourseMark {
        CourseMark(id: "a", kind: .water, meters: meters, lat: coordinate.lat, lon: coordinate.lon)
    }

    private func passes(_ coordinate: Coordinate, on path: [GarminCoursePoint]) -> [Double] {
        CourseMarks.passes([water(coordinate)], on: path)[0].meters.map { $0.rounded() }
    }

    private var marked: SavedCourse {
        var course = CourseRouteFixtures.course(meters: 10_000)
        course.marks = [
            CourseMark(id: "agua", kind: .water, meters: 2_100, lat: latitude(course, at: 2_100), lon: -50),
            CourseMark(id: "faixa", kind: .crossing, meters: 4_000, lat: latitude(course, at: 4_000), lon: -50),
        ]
        return course
    }

    @Test func oldDocumentStillDecodes() throws {
        let json = """
        {"id":"orla","name":"Orla","origin":"garmin","kind":"loop","meters":1000,"gain":5,"points":[{"lat":-10,"lon":-50}]}
        """

        let course = try JSONDecoder().decode(SavedCourse.self, from: Data(json.utf8))

        #expect(course.marks.isEmpty)
        #expect(course.name == "Orla")
        #expect(course.garminCourseId == nil)
        #expect(course.points == [CoursePoint(lat: -10, lon: -50, alt: nil)])
    }

    @Test func courseWithoutMarksKeepsTheOldShape() throws {
        var course = marked
        course.marks = []

        let json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(course)) as? [String: Any])

        #expect(Set(json.keys) == ["id", "name", "origin", "kind", "meters", "gain", "points"])
    }

    @Test func marksRoundTripThroughJSON() throws {
        var course = marked
        course.garminCourseId = 7

        let decoded = try JSONDecoder().decode(SavedCourse.self, from: JSONEncoder().encode(course))

        #expect(decoded == course)
    }

    @Test func suggestsNearbyCrossingsOnce() {
        let crossings = [coordinate(north: 90), coordinate(north: 5), coordinate(north: 30), coordinate(north: 250, east: 20)]

        let marks = CourseMarks.suggested(path: straight, crossings: crossings)

        #expect(marks.map { $0.meters.rounded() } == [5, 90])
        #expect(marks.allSatisfy { $0.kind == .crossing })
        #expect(Set(marks.map(\.id)).count == 2)
    }

    @Test func countsCrossingsUpToTwelveMetersAndPlacesThemOnThePath() throws {
        let crossings = [coordinate(north: 100, east: 11), coordinate(north: 300, east: -13)]

        let marks = CourseMarks.suggested(path: straight, crossings: crossings)

        let mark = try #require(marks.first)
        #expect(marks.count == 1)
        #expect(abs(mark.meters - 100) < 1)
        #expect(abs(mark.lat - coordinate(north: 100).lat) < 0.000_01)
        #expect(abs(mark.lon - -50) < 0.000_01)
    }

    @Test func mergesByDistanceFromTheMarkThatStayed() {
        let crossings = [0.0, 50, 100, 170].map { coordinate(north: $0) }

        let marks = CourseMarks.suggested(path: straight, crossings: crossings)

        #expect(marks.map { $0.meters.rounded() } == [0, 100, 170])
    }

    @Test func crossingOnAPlacePassedTwiceYieldsOneMark() {
        let loop = path([
            coordinate(north: 0), coordinate(north: 200), coordinate(north: 200, east: 200), coordinate(north: 0, east: 200),
            coordinate(north: 0),
        ])

        let marks = CourseMarks.suggested(path: loop, crossings: [coordinate(north: 0)])

        #expect(marks.map { $0.meters.rounded() } == [0])
    }

    @Test(arguments: [90.0, 200, 350, 480, 610, 700, 790, 830]) func intersectionOnASpurYieldsOneMark(meters: Double) {
        let nodes = [(0.0, 0.0), (4, 5), (-4, 5), (5, -5), (-5, -4)].map { coordinate(north: 1_000 + meters * 0.6 + $0.0, east: meters * 0.8 + $0.1) }

        #expect(CourseMarks.suggested(path: sampledSpur, crossings: nodes).count == 1)
    }

    @Test func crossingsOnBothSidesOfTheLoopSeamYieldOneMark() {
        let square = path([
            coordinate(north: 0), coordinate(north: 200), coordinate(north: 200, east: 200), coordinate(north: 0, east: 200), coordinate(north: 0),
        ])

        let marks = CourseMarks.suggested(path: square, crossings: [coordinate(north: 20), coordinate(north: 0, east: 20)])

        #expect(marks.map { $0.meters.rounded() } == [20])
    }

    @Test func ordinaryPointHasOnePass() {
        #expect(passes(coordinate(north: 200, east: 8), on: straight) == [200])
        #expect(passes(coordinate(north: 500), on: spur) == [500])
    }

    @Test func stemOfALoopHasAPassOnEachWay() {
        let total = (stem.last?.distance ?? 0).rounded()

        #expect(passes(coordinate(north: 400), on: stem) == [400, total - 400])
    }

    @Test func spurHasTwoPassesAndItsTipHasOne() {
        #expect(passes(coordinate(north: 1_000, east: 300), on: spur) == [1_300, 2_500])
        #expect(passes(coordinate(north: 1_000, east: 900), on: spur) == [1_900])
        #expect(passes(coordinate(north: 1_000, east: 893), on: spur).count == 1)
    }

    @Test func middleOfAFigureEightHasTwoPasses() throws {
        let eight = path([
            coordinate(north: 0), coordinate(north: 1_000, east: 1_000), coordinate(north: 1_000), coordinate(north: 0, east: 1_000), coordinate(north: 0),
        ])

        let found = passes(coordinate(north: 500, east: 500), on: eight)

        try #require(found.count == 2)
        #expect(abs(found[0] - 707) < 3)
        #expect(abs(found[1] - 3_121) < 6)
    }

    @Test func pointNearTheStartOfALoopHasAPassOnEachSideOfTheSeam() {
        let square = path([
            coordinate(north: 0), coordinate(north: 200), coordinate(north: 200, east: 200), coordinate(north: 0, east: 200), coordinate(north: 0),
        ])

        #expect(passes(coordinate(north: 5), on: square) == [5, 800])
        #expect(passes(coordinate(north: 0, east: 5), on: square) == [0, 795])
        #expect(passes(coordinate(north: 0), on: square) == [0, 800])
    }

    @Test(arguments: [
        (-5.0, 4_000.0, [0.0, 4_000]), (5, 4_000, [5, 3_995]),
        (-5, 7_600, [0, 7_595]), (5, 7_600, [0, 7_600]),
        (-5, 15_200, [0, 7_595, 15_195]), (5, 15_200, [0, 7_600, 15_200]),
    ]) func waterBesideTheStartOfALoopCountsAtTheStartAndAtTheFinish(offset: Double, workout: Double, expected: [Double]) {
        let loop = path([
            coordinate(north: 0), coordinate(north: 1_900), coordinate(north: 1_900, east: 1_900), coordinate(north: 0, east: 1_900), coordinate(north: 0),
        ])
        var course = CourseRouteFixtures.course(meters: 7_600)
        course.points = loop.map { CoursePoint(lat: $0.latitude, lon: $0.longitude, alt: nil) }
        course.meters = loop.last?.distance ?? 0
        course.marks = [water(offset < 0 ? coordinate(north: 0, east: -offset) : coordinate(north: offset))]
        let laps = (workout / 7_600).rounded(.down)
        let meters = laps == 0 ? workout : laps * course.meters

        let found = CourseRouteDrawing(CourseRouteFixtures.resolved(course, meters: meters)).markPositions.water

        #expect(found.count == expected.count)
        #expect(zip(found, expected).allSatisfy { abs($0 - $1) < 3 })
    }

    @Test func saveNoticeDependsOnTheCrossingsAlreadyFound() {
        let found = [CourseMark(id: "a", kind: .crossing, meters: 0, lat: 0, lon: 0)]

        #expect(CourseMarkText.saveNotice([water(coordinate(north: 0))], state: .loading) == CourseMarkText.savesWithoutCrossings)
        #expect(CourseMarkText.saveNotice(found, state: .loading) == CourseMarkText.savesWithSomeCrossings)
        #expect(CourseMarkText.saveNotice([], state: .done(.failed)) == nil)
    }

    @Test func markAwayFromThePathKeepsItsStoredMeters() {
        #expect(CourseMarks.passes([water(coordinate(north: 100, east: 40), meters: 100)], on: straight)[0].meters == [100])
    }

    @Test func workoutCountsEveryPassOfTheStem() throws {
        var course = CourseRouteFixtures.course(meters: 10_000)
        course.points = stem.map { CoursePoint(lat: $0.latitude, lon: $0.longitude, alt: nil) }
        let length = try #require(stem.last?.distance)
        course.meters = length
        let crossing = coordinate(north: 700)
        course.marks = [water(coordinate(north: 400), meters: 400), CourseMark(id: "faixa", kind: .crossing, meters: 700, lat: crossing.lat, lon: crossing.lon)]

        let twice = CourseRouteDrawing(CourseRouteFixtures.resolved(course, meters: length * 2))
        #expect(zip(twice.markPositions.water, [400, length - 400, length + 400, length * 2 - 400]).allSatisfy { abs($0 - $1) < 1 })
        #expect(twice.markPositions.water.count == 4)
        #expect(CourseMarkText.onTheWay(.crossing, twice.markPositions) == "4 no caminho")
        #expect(twice.marks.count == 2)

        let short = CourseRouteDrawing(CourseRouteFixtures.resolved(course, meters: 2_000))
        #expect(short.markPositions.water.map { $0.rounded() } == [400, 1_600])
    }

    @MainActor
    @Test func crossingsUnderTheMarkersAreNotDrawn() {
        let marker = CourseMapCover(coordinate: CLLocationCoordinate2D(latitude: -10, longitude: -50), points: 20)
        let scale = 0.1 / MKMapPointsPerMeterAtLatitude(-10)
        func mark(_ id: String, _ kind: CourseMarkKind, north: Double) -> CourseMark {
            CourseMark(id: id, kind: kind, meters: north, lat: coordinate(north: north).lat, lon: -50)
        }
        let marks = [mark("agua", .water, north: 10), mark("perto", .crossing, north: 150), mark("longe", .crossing, north: 250)]

        #expect(CourseMapView.marks(marks, clearOf: [marker], scale: scale).map(\.id) == ["agua", "longe"])
        #expect(CourseMapView.marks(marks, clearOf: [], scale: scale).count == 3)
    }

    @Test func pathWithoutSegmentsSuggestsNothing() {
        #expect(CourseMarks.suggested(path: [], crossings: [coordinate(north: 0)]).isEmpty)
        #expect(CourseMarks.suggested(path: path([coordinate(north: 0)]), crossings: [coordinate(north: 0)]).isEmpty)
    }

    @Test func marksDoNotChangeTheSentSignature() throws {
        var plain = marked
        plain.marks = []
        let workout = TrainerWorkout(
            day: Day(iso: "2026-12-05")!, kind: .long, title: "Treino", totalMeters: 20_000,
            steps: [TrainerStep(kind: .steady, meters: 20_000, paceLow: 290, paceHigh: 304)], rationale: "r"
        )
        func item(_ course: SavedCourse) -> TrainerSendItem? {
            TrainerSendBuilder.runItem(workout, course: CourseRouteFixtures.resolved(course, meters: workout.totalMeters))
        }

        let before = try #require(item(plain))
        let after = try #require(item(marked))

        #expect(before.courseId == plain.id)
        #expect(after.signature == before.signature)
    }

    @Test func markOnAStreetPassedTwiceKeepsItsPass() throws {
        let there = [coordinate(north: 0), coordinate(north: 1_000), coordinate(north: 1_000, east: 5), coordinate(north: 0, east: 5)]
        let mark = CourseMark(id: "a", kind: .water, meters: 1_705, lat: coordinate(north: 300, east: 2.4).lat, lon: coordinate(north: 300, east: 2.4).lon)

        let stored = try #require(CourseMarks.stored([mark], on: path(there), kind: .outAndBack).first)

        #expect(abs(stored.meters - 1_705) < 2)
        #expect(stored.id == "a")
    }

    @Test func markAtTheEndOfALoopIsStoredAtTheStart() {
        let square = path([
            coordinate(north: 0), coordinate(north: 200), coordinate(north: 200, east: 200), coordinate(north: 0, east: 200), coordinate(north: 0),
        ])
        let start = coordinate(north: 0)
        let mark = CourseMark(id: "a", kind: .water, meters: square.last?.distance ?? 0, lat: start.lat, lon: start.lon)

        #expect(CourseMarks.stored([mark], on: square, kind: .loop).map(\.meters) == [0])
        #expect(CourseMarks.stored([mark], on: square, kind: .outAndBack).map { $0.meters.rounded() } == [800])
    }

    @Test func workoutListsTheWaterOnBothWays() {
        let resolved = CourseRouteFixtures.resolved(marked, meters: 8_000)
        let drawing = CourseRouteDrawing(resolved)

        #expect(CourseMarkText.onTheWay(.water, drawing.markPositions) == "km\u{00A0}2,1 · km\u{00A0}5,9")
        #expect(CourseMarkText.onTheWay(.crossing, drawing.markPositions) == "1 no caminho")
        #expect(drawing.marks.map(\.id) == ["agua", "faixa"])
    }

    @Test func shortWorkoutReachesNoMark() {
        let drawing = CourseRouteDrawing(CourseRouteFixtures.resolved(marked, meters: 3_000))

        #expect(CourseMarkText.onTheWay(.water, drawing.markPositions) == "nenhuma no trecho")
        #expect(CourseMarkText.onTheWay(.crossing, drawing.markPositions) == "nenhum no caminho")
        #expect(drawing.marks.isEmpty)
    }

    @Test func suggestedTextLastsUntilTheUserChangesTheCrossings() {
        let marks = (0..<24).map { CourseMark(id: "\($0)", kind: .crossing, meters: Double($0), lat: 0, lon: 0) }

        #expect(CourseMarkText.crossings(marks, state: .done(.none), hasChanged: false) == "24 sugeridos pelo mapa")
        #expect(CourseMarkText.crossings(Array(marks.prefix(1)), state: .done(.failed), hasChanged: false) == "1 sugerido pelo mapa")
        #expect(CourseMarkText.crossings(marks, state: .done(.none), hasChanged: true) == "24")
        #expect(CourseMarkText.crossings([], state: .done(.none), hasChanged: false) == "nenhum")
        #expect(CourseMarkText.crossings([], state: .done(.failed), hasChanged: false).isEmpty)
        #expect(CourseMarkText.notice(.done(.failed)) == "Não deu para buscar os cruzamentos.")
    }
}
