import Foundation
import Insights
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct CoursePointToPointTests {
    private typealias T = CourseRouteText
    private static let name = "Casa ao parque"

    private func saved(_ meters: Double, altitude: Bool = true) -> SavedCourse {
        CourseRouteFixtures.course(Self.name, kind: .pointToPoint, meters: meters, altitude: altitude)
    }

    private func resolved(course: Double, workout: Double) -> ResolvedCourse {
        CourseRouteFixtures.resolved(saved(course), meters: workout)
    }

    @Test(arguments: [
        (10_000.0, 8_000.0, "Pare no km 8.", "Largue no ponto verde. Faltam 2 km para a chegada."),
        (10_000, 9_000, "Pare no km 9.", "Largue no ponto verde. Falta 1 km para a chegada."),
        (10_000, 9_700, "Pare no km 9,7.", "Largue no ponto verde. Faltam 300 m para a chegada."),
        (10_040, 10_000, "Pare no km 10.", "Largue no ponto verde. Faltam 40 m para a chegada."),
        (10_000, 10_000, "Da largada à chegada.", "Largue no ponto verde e termine na bandeira."),
        (10_004, 10_000, "Da largada à chegada.", "Largue no ponto verde e termine na bandeira."),
        (9_996, 10_000, "Da largada à chegada.", "Largue no ponto verde e termine na bandeira."),
        (9_940, 10_000, "Da largada à chegada.", "Largue no ponto verde. O treino acaba 60 m depois da chegada."),
        (10_000, 12_000, "Vire no km 10.", "Vá até a chegada e volte 2 km pelo mesmo caminho."),
        (10_000, 10_300, "Vire no km 10.", "Vá até a chegada e volte 300 m pelo mesmo caminho."),
        (10_000, 20_000, "Vire no km 10.", "Vá até a chegada e volte à largada."),
        (10_000, 20_060, "Vire no km 10.", "Vá até a chegada e volte à largada. O treino acaba 60 m depois da largada."),
        (4_000, 9_000, "Vire no km 4.", "Vire na chegada e na largada. Na última ida, pare depois de 1 km."),
        (4_000, 12_000, "Vire no km 4.", "Vire na chegada e na largada. Termina na chegada."),
        (4_000, 13_000, "Vire no km 4 e no km 12.", "Vire na chegada e na largada. No último retorno, volte só 1 km."),
        (4_000, 16_000, "Vire no km 4 e no km 12.", "Vire na chegada e na largada. Termina na largada."),
        (1_000, 9_000, "4 idas e voltas e mais 1 km.", "Vire na chegada e na largada. Termina na chegada."),
        (1_000, 8_000, "4 idas e voltas.", "Vire na chegada e na largada. Termina na largada."),
    ])
    func headlineAndDetail(course: Double, workout: Double, headline: String, detail: String) {
        let resolved = resolved(course: course, workout: workout)

        #expect(T.headline(resolved) == headline)
        #expect(T.detail(resolved) == detail)
    }

    @Test func shortLineCarriesTheNameAndTheCut() {
        #expect(T.line(resolved(course: 10_000, workout: 8_000)) == "Casa ao parque · pare no km 8")
        #expect(T.line(resolved(course: 10_000, workout: 12_000)) == "Casa ao parque · vire no km 10")
        #expect(T.line(resolved(course: 10_000, workout: 10_000)) == "Casa ao parque · da largada à chegada")
    }

    @Test func captionCountsOnlyTheDrawnWay() {
        #expect(T.caption(resolved(course: 10_000, workout: 8_000)) == "padrão do longão · 8 de 10 km")
        #expect(T.caption(resolved(course: 10_000, workout: 12_000)) == "padrão do longão · 10 km")
    }

    @Test func spokenLabelsNeverSendTheRunnerBackToTheStart() {
        let short = resolved(course: 10_000, workout: 8_000)
        let long = resolved(course: 10_000, workout: 12_000)

        #expect(T.mapLabel(short) == "Mapa do percurso. Pare no km 8. Largue no ponto verde. Faltam 2 km para a chegada.")
        #expect(T.mapLabel(long) == "Mapa do percurso. Vire no km 10. Vá até a chegada e volte 2 km pelo mesmo caminho.")
        #expect(T.fact(short) == "Percurso do dia: Casa ao parque, ponto a ponto de 10 km. Pare no km 8. Largue no ponto verde. Faltam 2 km para a chegada.")
        #expect(T.altitudeLabel(resolved(course: 10_000, workout: 10_000), variation: 45, climb: 31)
            == "Altimetria do treino, com 45 m de variação e 31 m de subida. Da largada à chegada. Largue no ponto verde e termine na bandeira.")
    }

    @Test func sizeAndClimbCountOnlyTheDrawnWay() {
        var course = saved(10_240)
        course.points = course.points.enumerated().map { index, point in
            CoursePoint(lat: point.lat, lon: point.lon, alt: index < 100 ? Double(index) : 100 - Double(index - 100) / 2)
        }
        course.gain = 100

        #expect(abs(CourseResolver.roundMeters(course) - 10_240) < 1)
        #expect(CourseResolver.roundGain(course) == 100)
        #expect(CourseText.nominal(course) == "10 km")
        #expect(CourseText.summary(course) == "Ponto a ponto · 10 km · ↑ 100 m")
        #expect(CourseText.measured(course) == "Ponto a ponto · medido: 10,2 km")
        #expect(CourseText.altimetry(variation: 100, kind: .pointToPoint) == "Altimetria · 100 m de variação · da largada à chegada")
        #expect(CourseText.altimetry(variation: 12, kind: .loop) == "Altimetria · 12 m de variação · por volta")
        #expect(CourseText.altimetry(variation: 12, kind: .outAndBack) == "Altimetria · 12 m de variação · na ida")
    }

    @Test func shortWorkoutDrawsTheStopAndLeavesTheRestDotted() {
        let drawing = CourseRouteDrawing(resolved(course: 10_000, workout: 8_000))

        #expect(abs((drawing.used.last?.distance ?? 0) - 8_000) < 1)
        #expect(abs((drawing.rest.first?.distance ?? 0) - 8_000) < 1)
        #expect(abs((drawing.rest.last?.distance ?? 0) - 10_000) < 1)
        #expect(drawing.turn == nil)
        #expect(drawing.turns.isEmpty)
        #expect(abs((drawing.finish?.distance ?? 0) - 10_000) < 1)
        #expect(abs((drawing.stop?.distance ?? 0) - 8_000) < 1)
        #expect(abs(drawing.totalMeters - 8_000) < 1)
        #expect(abs((drawing.segments.last?.endMeters ?? 0) - 8_000) < 1)
    }

    @Test func longWorkoutTurnsAtTheFinishAndStopsOnTheWayBack() {
        let drawing = CourseRouteDrawing(resolved(course: 10_000, workout: 12_000))

        #expect(drawing.rest.isEmpty)
        #expect(drawing.turn == nil)
        #expect(drawing.turns.count == 1)
        #expect(abs((drawing.turns.first ?? 0) - 10_000) < 1)
        #expect(abs((drawing.finish?.distance ?? 0) - 10_000) < 1)
        #expect(abs((drawing.stop?.distance ?? 0) - 8_000) < 1)
        #expect(abs((drawing.profile.last?.meters ?? 0) - 12_000) < 1)
    }

    @Test func wholeWayHasNoStopMark() {
        let exact = CourseRouteDrawing(resolved(course: 10_000, workout: 10_000))
        let overrun = CourseRouteDrawing(resolved(course: 9_950, workout: 10_000))
        let doubled = CourseRouteDrawing(resolved(course: 10_000, workout: 20_000))

        #expect(exact.stop == nil && exact.finish != nil && exact.rest.isEmpty)
        #expect(overrun.stop == nil && overrun.turns.isEmpty)
        #expect(doubled.stop == nil)
    }

    @Test func otherKindsHaveNoFinishFlag() {
        let loop = CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(meters: 18_210), meters: 8_000))
        let outAndBack = CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(kind: .outAndBack, meters: 5_000), meters: 8_000))

        #expect(loop.finish == nil && loop.stop == nil && loop.turn != nil)
        #expect(outAndBack.finish == nil && outAndBack.stop == nil && outAndBack.turn != nil)
    }

    @Test func altitudeOfTheReturnIsMirroredOverTheStretchItComesBack() {
        let drawing = CourseRouteDrawing(resolved(course: 10_000, workout: 12_000))
        let turn = drawing.profile.last { $0.meters <= 10_000 }
        let before = drawing.profile.last { $0.meters <= 9_000 }
        let after = drawing.profile.first { $0.meters >= 11_000 }

        #expect(turn != nil)
        #expect(abs((before?.altitude ?? 0) - (after?.altitude ?? 1_000)) < 1)
    }

    @Test func structureNamesTheWayAndTheReturn() throws {
        #expect(try headers(meters: 8_000) == ["Ida"])
        #expect(try headers(meters: 12_000) == ["Ida", "Retorno"])
        #expect(try headers(course: 4_000, meters: 13_000) == ["Ida 1 de 2", "Retorno 1 de 2", "Ida 2 de 2", "Retorno 2 de 2"])
    }

    @Test(arguments: [8_000.0, 10_000, 12_000, 25_000])
    func appAndEngineShareTheSameRoute(meters: Double) {
        let course = saved(10_000)
        let workout = workout(meters)
        let route = CourseResolver.route(course, meters: meters)

        let steps = CourseResolver.coursed(workout, ResolvedCourse(course: course, source: .override, route: route)).steps

        #expect(route == CourseSegments.route(profile: CourseResolver.profile(course), kind: .pointToPoint, meters: meters))
        #expect(Set(steps.compactMap { $0.course?.lap }) == Set(route.legs.indices))
        #expect(abs(steps.reduce(0) { $0 + $1.meters * Double(max($1.repeats, 1)) } - meters) < 1)
    }

    @Test func storedMarkNearTheFinishIsNotMovedToTheStart() {
        let course = saved(5_000)
        let path = CourseResolver.measured(course)
        let end = path[path.count - 1]
        let mark = CourseMark(id: "agua", kind: .water, meters: end.distance, lat: end.latitude, lon: end.longitude)

        #expect(abs((CourseMarks.stored([mark], on: path, kind: .pointToPoint).first?.meters ?? 0) - end.distance) < 1)
        #expect(CourseMarks.stored([mark], on: path, kind: .loop).first?.meters == 0)
    }

    @Test func editorAcceptsTwoTapsAndDescribesOnlyTheWay() {
        #expect(CourseEditorConstants.minimumTaps(.pointToPoint) == 2)
        #expect(CourseEditorText.kindOptions.map(\.title) == ["Volta fechada", "Ida e volta", "Ponto a ponto"])
        #expect(CourseEditorText.kindNote(.pointToPoint) == "Largada e chegada em lugares diferentes. O app não soma o retorno.")
        #expect(CourseEditorText.detail(kind: .pointToPoint, measured: 10_200, nominal: 10_000) == "medido: 10,2 km")
        #expect(CourseEditorText.detail(kind: .pointToPoint, measured: 10_020, nominal: 10_000) == nil)
    }

    @Test func editorProfileHasNoTurnAndNoReturn() throws {
        let points = CourseResolver.measured(saved(5_000))
        let profile = try #require(CourseEditorProfile(points, kind: .pointToPoint))
        let roundTrip = try #require(CourseEditorProfile(points, kind: .outAndBack))

        #expect(profile.turns.isEmpty)
        #expect(abs(profile.meters - 5_000) < 1)
        #expect(roundTrip.turns.count == 1)
        #expect(abs(roundTrip.meters - 10_000) < 1)
    }

    @Test func savedCourseRoundTripsTheKind() throws {
        let course = saved(5_000)

        let json = try JSONEncoder().encode(course)

        #expect(String(decoding: json, as: UTF8.self).contains(#""kind":"pointToPoint""#))
        #expect(try JSONDecoder().decode(SavedCourse.self, from: json) == course)
    }

    private func workout(_ meters: Double) -> TrainerWorkout {
        TrainerWorkout(
            day: Day(iso: "2026-12-05")!, kind: .long, title: "Treino", totalMeters: meters,
            steps: [TrainerStep(kind: .steady, meters: meters, paceLow: 290, paceHigh: 304)], rationale: "r"
        )
    }

    private func headers(course meters: Double = 10_000, meters workoutMeters: Double) throws -> [String] {
        let course = saved(meters)
        let resolved = ResolvedCourse(course: course, source: .override, route: CourseResolver.route(course, meters: workoutMeters))
        return CourseStructure.rows(CourseResolver.coursed(workout(workoutMeters), resolved), route: resolved.route, bands: [])
            .filter(\.isHeader).map { $0.title.components(separatedBy: " · ")[0] }
    }
}
