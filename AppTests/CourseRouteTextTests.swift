import Foundation
import Metrics
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct CourseRouteTextTests {
    private typealias T = CourseRouteText
    private static let sameSpot = "Largue no ponto verde e termine no mesmo lugar."

    private func resolved(_ kind: CourseKind = .loop, course: Double, workout: Double) -> ResolvedCourse {
        CourseRouteFixtures.resolved(CourseRouteFixtures.course(kind: kind, meters: course), meters: workout)
    }

    @Test(arguments: [
        (CourseKind.loop, 18_210.0, 8_000.0, "Vire no km 4.", sameSpot),
        (.loop, 18_210, 18_000, "Uma volta.", "O treino acaba 210 m antes da largada."),
        (.loop, 18_210, 20_000, "Uma volta e mais 1,8 km.", "Depois da volta, vire no km 19,1. Termina na largada."),
        (.outAndBack, 5_000, 12_000, "Vire no km 5 e no km 11.", sameSpot),
        (.loop, 400, 10_000, "25 voltas.", sameSpot),
        (.loop, 9_000, 18_000, "2 voltas.", sameSpot),
        (.loop, 9_100, 20_000, "2 voltas e mais 1,8 km.", "Depois das voltas, vire no km 19,1. Termina na largada."),
        (.loop, 9_940, 10_000, "Uma volta.", "O treino acaba 60 m depois da largada."),
        (.loop, 9_992, 10_000, "Uma volta.", sameSpot),
        (.loop, 10_008, 10_000, "Uma volta.", sameSpot),
        (.outAndBack, 4_970, 10_000, "Vire no km 5.", "O treino acaba 60 m depois da largada."),
        (.outAndBack, 2_000, 12_000, "Vire no km 2, no km 6 e no km 10.", sameSpot),
        (.outAndBack, 500, 8_000, "8 idas e voltas.", "Vire na ponta e na largada. Termina onde largou."),
        (.outAndBack, 500, 8_400, "8 idas e voltas e mais 400 m.", "Depois, siga 200 m e volte. Termina na largada."),
        (.outAndBack, 500, 8_600, "8 idas e voltas e mais 0,6 km.", "Depois, vire no km 8,3. Termina na largada."),
        (.loop, 9_890, 10_000, "Uma volta e mais 110 m.", "Depois da volta, siga 60 m e volte. Termina na largada."),
        (.loop, 4_945, 10_000, "2 voltas e mais 110 m.", "Depois das voltas, siga 60 m e volte. Termina na largada."),
    ])
    func headlineAndDetail(kind: CourseKind, course: Double, workout: Double, headline: String, detail: String) {
        let resolved = resolved(kind, course: course, workout: workout)

        #expect(T.headline(resolved) == headline)
        #expect(T.detail(resolved) == detail)
    }

    @Test func lineCarriesTheNameAndTheCut() {
        #expect(T.line(resolved(course: 18_210, workout: 20_000)) == "Volta da lagoa · uma volta e mais 1,8 km")
        #expect(T.line(resolved(course: 18_210, workout: 8_000)) == "Volta da lagoa · vire no km 4")
    }

    @Test func courseWithoutPointsKeepsOnlyTheName() {
        var course = CourseRouteFixtures.course(meters: 5_000)
        course.points = []
        let empty = CourseRouteFixtures.resolved(course, meters: 8_000)

        #expect(T.headline(empty).isEmpty)
        #expect(T.detail(empty).isEmpty)
        #expect(T.line(empty) == "Volta da lagoa")
    }

    @Test func captionShowsTheShareOfTheCourseOnlyWhenItIsPartial() {
        #expect(T.caption(resolved(course: 18_210, workout: 8_000)) == "padrão do longão · 8 de 18 km")
        #expect(T.caption(resolved(course: 18_210, workout: 18_000)) == "padrão do longão · 18 km")
        #expect(T.caption(resolved(course: 18_210, workout: 20_000)) == "padrão do longão · 18 km")
        #expect(T.caption(resolved(.outAndBack, course: 5_040, workout: 8_500)) == "padrão do longão · 8,5 de 10 km")
    }

    @Test func chatFactTellsTurnLapsAndFinish() {
        #expect(T.fact(resolved(course: 18_210, workout: 8_000)) == "Percurso do dia: Volta da lagoa, volta de 18 km. Vire no km 4 e volte pelo mesmo caminho. Termina na largada.")
        #expect(T.fact(resolved(course: 18_210, workout: 18_000)) == "Percurso do dia: Volta da lagoa, volta de 18 km. Uma volta. O treino acaba 210 m antes da largada.")
        #expect(T.fact(resolved(course: 18_210, workout: 20_000)) == "Percurso do dia: Volta da lagoa, volta de 18 km. Uma volta e mais 1,8 km. Depois da volta, vire no km 19,1. Termina na largada.")
        #expect(T.fact(resolved(.outAndBack, course: 5_000, workout: 12_000)) == "Percurso do dia: Volta da lagoa, ida e volta de 10 km. Vire no km 5 e no km 11. Termina na largada.")
    }

    @Test func chatKeepsLapsOnlyForTheGarminSuggestion() {
        let garmin = CourseSuggestion(name: "Lago", lapKilometers: 5, plan: .laps(2), elevationGain: nil, profile: [])
        let day = CourseSuggestion(name: "Volta da lagoa", lapKilometers: 18.2, plan: .route("Percurso do dia."), elevationGain: nil, profile: [])

        #expect(PlannedChatContextBuilder.courseFact(garmin) == "Percurso sugerido: Lago, volta de 5,0 km, 2 voltas.")
        #expect(PlannedChatContextBuilder.courseFact(day) == "Percurso do dia.")
    }

    @Test func labelsSayTheRouteInWords() {
        #expect(T.mapLabel(resolved(course: 18_210, workout: 8_000)) == "Mapa do percurso. Vire no km 4. Termina na largada.")
        #expect(T.altitudeLabel(resolved(course: 18_210, workout: 20_000), variation: 45, climb: 31)
            == "Altimetria do treino, com 45 m de variação e 31 m de subida. Uma volta e mais 1,8 km. Depois da volta, vire no km 19,1. Termina na largada.")
    }

    @Test func finishedWorkoutNamesTheWayBackAsReturn() {
        let targets: [CourseTarget] = [target(0, nil), target(1, .out), target(2, .back)]
        let rounds: [CourseTarget] = [target(0, .out), target(1, .back), target(2, .out), target(3, .back)]

        #expect(CourseReviewText.legTitles(targets) == [0: "Volta 1", 1: "Ida", 2: "Retorno"])
        #expect(CourseReviewText.legTitles(rounds) == [0: "Ida 1", 1: "Retorno 1", 2: "Ida 2", 3: "Retorno 2"])
        #expect(CourseReviewText.legTitles([target(0, nil), target(1, nil)]) == [0: "Volta 1", 1: "Volta 2"])
        #expect(CourseReviewText.show("Retorno") == "Ver retorno")
    }

    private func target(_ lap: Int, _ leg: CourseTargetLeg?) -> CourseTarget {
        CourseTarget(startMeters: Double(lap) * 1_000, meters: 1_000, terrain: .flat, grade: 0, lap: lap, paceShift: 0, leg: leg)
    }
}
