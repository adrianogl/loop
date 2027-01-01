import Foundation
import GarminAPI
import Insights
import Metrics
import Testing
import LoopCore
@testable import loop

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
            typeBindings: [.long: ["orla"], .easy: ["orla"]],
            dayBindings: [CourseDayBinding(weekday: 2, type: .easy, courseIds: ["parque"])]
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

    @Test func typeBindingResolvesWithTheRoute() {
        let resolved = CourseResolver.resolve(workout(.long, day: saturday), library: library, overrides: [:])

        #expect(resolved?.course.id == "orla")
        #expect(resolved?.source == .type(.long))
        #expect(resolved?.route.legs.map(\.role) == [.lap, .lap])
    }

    @Test func dayBindingWinsOverTypeBinding() {
        let resolved = CourseResolver.resolve(workout(.easy, day: tuesday, meters: 8_000), library: library, overrides: [:])

        #expect(resolved?.course.id == "parque")
        #expect(resolved?.route.legs.map(\.role) == [.lap, .out, .back])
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
        all.typeBindings = Dictionary(uniqueKeysWithValues: CourseWorkoutType.allCases.map { ($0, ["orla"]) })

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

    @Test func structureOpensFirstLapAndSummarizesRepeatedOnes() throws {
        let long = workout(.long, day: saturday)
        let resolved = try #require(CourseResolver.resolve(long, library: library, overrides: [:]))
        let coursed = CourseResolver.coursed(long, resolved)

        let rows = CourseStructure.rows(coursed, route: resolved.route, bands: [])
        let headers = rows.filter(\.isHeader).map(\.title)

        #expect(headers.count == 2)
        #expect(headers[0].hasPrefix("Volta 1 de 2 ·"))
        #expect(headers[1] == "Volta 2 de 2 · mesmos alvos")
        #expect(rows.contains { $0.title.contains("subida") && $0.course == .climb })
    }

    @Test func structureNamesOnlyFullLapsAsLaps() throws {
        #expect(try headers(CourseRouteFixtures.course(meters: 8_000), meters: 20_000) == ["Volta 1 de 2", "Volta 2 de 2", "Ida", "Retorno"])
        #expect(try headers(CourseRouteFixtures.course(meters: 18_210), meters: 20_000) == ["Volta", "Ida", "Retorno"])
        #expect(try headers(CourseRouteFixtures.course(kind: .outAndBack, meters: 5_000), meters: 8_000) == ["Ida", "Retorno"])
        #expect(try headers(CourseRouteFixtures.course(kind: .outAndBack, meters: 5_000), meters: 14_000) == ["Ida 1 de 2", "Retorno 1 de 2", "Ida 2 de 2", "Retorno 2 de 2"])
    }

    @Test func structureWithoutAltitudeHasNoLegHeaders() throws {
        let course = CourseRouteFixtures.course(meters: 18_210, altitude: false)
        #expect(try headers(course, meters: 8_000).isEmpty)
        #expect(CourseResolver.route(course, meters: 8_000).legs.map(\.role) == [.out, .back])
    }

    @Test(arguments: [(CourseKind.loop, 8_000.0), (.loop, 18_000), (.loop, 20_000), (.outAndBack, 8_000), (.outAndBack, 40_000)])
    func appAndEngineShareTheSameRoute(kind: CourseKind, meters: Double) {
        var course = CourseRouteFixtures.course(kind: kind, meters: 18_210)
        course.meters = 17_000
        let workout = workout(.long, day: saturday, meters: meters)
        let route = CourseResolver.route(course, meters: meters)

        let steps = CourseResolver.coursed(workout, ResolvedCourse(course: course, source: .override, route: route)).steps

        #expect(route == CourseSegments.route(profile: CourseResolver.profile(course), kind: kind, meters: meters))
        #expect(Set(steps.compactMap { $0.course?.lap }) == Set(route.legs.indices))
        #expect(steps.allSatisfy { step in step.course.map { ($0.role ?? .lap) == route.legs[$0.lap].role } ?? false })
    }

    @Test(arguments: [
        (CourseKind.loop, 18_210.0, 17_650.0), (.loop, 18_210, 20_000), (.outAndBack, 5_000, 10_000), (.loop, 9_000, 18_000),
    ], [CourseAltitudeGap.first, .middle, .last])
    func missingAltitudeKeepsTheSameRoute(course: (kind: CourseKind, length: Double, workout: Double), gap: CourseAltitudeGap) {
        let full = CourseRouteFixtures.course(kind: course.kind, meters: course.length)
        let gapped = CourseRouteFixtures.withoutAltitude(full, gap: gap)
        let workout = workout(.long, day: saturday, meters: course.workout)
        let route = CourseResolver.route(gapped, meters: course.workout)

        let steps = CourseResolver.coursed(workout, ResolvedCourse(course: gapped, source: .override, route: route)).steps

        #expect(gapped.points.contains { $0.alt == nil })
        #expect(route == CourseResolver.route(full, meters: course.workout))
        #expect(route == CourseSegments.route(profile: CourseResolver.profile(gapped), kind: course.kind, meters: course.workout))
        #expect(Set(steps.compactMap { $0.course?.lap }) == Set(route.legs.indices))
        #expect(steps.allSatisfy { step in step.course.map { ($0.role ?? .lap) == route.legs[$0.lap].role } ?? false })
    }

    @Test func profileRepeatsTheNearestAltitudeAtTheEnds() {
        let full = CourseRouteFixtures.course(meters: 18_210)
        let start = CourseResolver.profile(CourseRouteFixtures.withoutAltitude(full, gap: .first))
        let end = CourseResolver.profile(CourseRouteFixtures.withoutAltitude(full, gap: .last))

        #expect(start.first?.distance == 0)
        #expect(start.first?.altitude == start.dropFirst().first?.altitude)
        #expect(end.last?.distance == CourseResolver.measured(full).last?.distance)
        #expect(end.last?.altitude == end.dropLast().last?.altitude)
        #expect(CourseResolver.profile(CourseRouteFixtures.course(meters: 18_210, altitude: false)).isEmpty)
    }

    @Test func stepOutsideTheRouteStillGetsARow() {
        let course = CourseRouteFixtures.course(meters: 9_000)
        let long = workout(.long, day: saturday, meters: 18_000)
        let coursed = CourseResolver.coursed(long, ResolvedCourse(course: course, source: .override, route: CourseResolver.route(course, meters: 18_000)))
        let shorter = CourseResolver.route(course, meters: 9_000)
        let outside = coursed.steps.filter { $0.course?.lap == 1 }.count

        let rows = CourseStructure.rows(coursed, route: shorter, bands: [])

        #expect(outside > 0)
        #expect(rows.filter { !$0.isHeader }.count == coursed.steps.count)
        #expect(CourseStructure.rows(coursed, route: CourseRoute(legs: [], finishGap: 0), bands: []).filter { !$0.isHeader }.count == coursed.steps.count)
    }

    @Test func pickersOfferTheThreeKinds() {
        #expect(CourseKind.allCases.map(CourseText.kindOption) == ["Volta fechada", "Ida e volta", "Ponto a ponto"])
        #expect(CourseText.kindNote(.loop) == nil)
        #expect(CourseText.kindNote(.outAndBack) == "Os pontos são só a ida e o app completa o retorno pelo mesmo caminho. Se a corrida já foi e voltou, escolha Volta fechada.")
        #expect(CourseText.kindNote(.pointToPoint) == "Largada e chegada em lugares diferentes. Treino de outro tamanho vira na metade e volta à largada.")
        #expect(CourseKind.allCases.map(CourseText.kindName) == ["Volta", "Ida e volta", "Ponto a ponto"])
    }

    @Test func headlineOfASteadyLongRunIgnoresTheTerrain() {
        let hilly = CourseRouteFixtures.course(meters: 18_210)
        for meters in [8_000.0, 18_000, 20_000] {
            let long = workout(.long, day: saturday, meters: meters)
            let resolved = CourseRouteFixtures.resolved(hilly, meters: meters)
            let row = TrainerDayRow(workout: long, status: .planned, run: nil, isChanged: false)

            #expect(TrainerText.daySummary(CourseResolver.coursed(long, resolved))?.contains("progressivo") == true)
            #expect(TrainerDayScreenText.summary(row)?.contains("progressivo") != true)
            #expect(TrainerDayScreenText.summary(row) == TrainerText.daySummary(long))
        }
    }

    @Test func listShowsTheRoundTripRounded() {
        let outAndBack = CourseRouteFixtures.course(kind: .outAndBack, meters: 5_040)
        let loop = CourseRouteFixtures.course(meters: 18_210)

        #expect(CourseText.nominal(outAndBack) == "10 km")
        #expect(CourseText.nominal(loop) == "18 km")
        #expect(CourseText.nominal(CourseRouteFixtures.course(meters: 9_800)) == "9,5 km")
        #expect(CourseText.nominal(CourseRouteFixtures.course(meters: 400)) == "0,4 km")
        #expect(CourseText.summary(outAndBack).hasPrefix("Ida e volta · 10 km · ↑ "))
        #expect(CourseText.measured(outAndBack) == "Ida e volta · medido: 10,1 km")
        #expect(CourseText.measured(CourseRouteFixtures.course(meters: 18_000)) == "Volta")
    }

    @Test func roundTripClimbsTheDescentOnTheWayBack() {
        var course = CourseRouteFixtures.course(kind: .outAndBack, meters: 2_000)
        course.points = course.points.enumerated().map { index, point in
            CoursePoint(lat: point.lat, lon: point.lon, alt: index < 100 ? Double(index) : 100 - Double(index - 100) / 2)
        }
        course.gain = 100

        #expect(CourseResolver.roundGain(course) == 150)
    }

    private func headers(_ course: SavedCourse, meters: Double) throws -> [String] {
        let workout = workout(.long, day: saturday, meters: meters)
        let resolved = ResolvedCourse(course: course, source: .override, route: CourseResolver.route(course, meters: meters))
        return CourseStructure.rows(CourseResolver.coursed(workout, resolved), route: resolved.route, bands: [])
            .filter(\.isHeader).map { $0.title.components(separatedBy: " · ")[0] }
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
