import Foundation
import GarminAPI
import Insights
import LoopCore
import Metrics
import Testing
import WorkoutAnalysis
@testable import loop

private typealias F = CourseHillOutsideFixtures
private typealias T = CourseTerrainFixtures

private func resolve(
    _ workout: TrainerWorkout, _ courses: [SavedCourse], types: [CourseWorkoutType: [String]], overrides: [Day: CourseChoice] = [:]
) -> ResolvedCourse? {
    CourseResolver.resolve(workout, library: CourseLibrary(courses: courses, typeBindings: types), overrides: overrides)
}

@Suite struct CourseHillOutsideTests {
    private let club = F.climb()
    private let mirante = T.course("Mirante", meters: 9_500, grades: [(1_200, 1_400, 0.05)])

    @Test(arguments: [CourseKind.loop, .outAndBack, .pointToPoint]) func courseThatOnlyClimbsSendsTheWarmupOutside(kind: CourseKind) throws {
        let resolved = try #require(resolve(T.hills, [F.climb(kind: kind)], types: [.hills: ["clube"]]))

        #expect(resolved.hill?.outside == CourseOutsidePart(meters: 3_000, isWarmup: true))
        #expect(resolved.hill?.hill.footMeters == 0 && resolved.hill?.hill.topMeters == 200)
        #expect(resolved.hill?.repeats == 8)
        #expect(resolved.route.legs.isEmpty)
        #expect(resolved.fast == nil)
    }

    @Test func hillRunLeavesTheWholeEasyPartOutside() throws {
        let resolved = try #require(resolve(F.hillRun, [club], types: [.hillRun: ["clube"]]))

        #expect(resolved.hill?.outside == CourseOutsidePart(meters: 7_800, isWarmup: false))
        #expect(resolved.hill?.hill.meters == 100)
        #expect(resolved.hill?.repeats == 6)
    }

    @Test func courseWithAFlatStretchKeepsTheWarmupOnIt() throws {
        let resolved = try #require(resolve(T.hills, [mirante], types: [.hills: ["mirante"]]))

        #expect(resolved.hill != nil && resolved.hill?.outside == nil)
        #expect(resolved.route.legs.last?.endMeters == 3_000)
        #expect(CourseRouteText.headline(resolved) == "Vire no km 2,1 e volte até a subida.")
    }

    @Test func flatCourseWithoutAHillStillGetsNoCourse() {
        let flat = F.climb("Reta", grade: 0)
        let library = CourseLibrary(courses: [flat], typeBindings: [.hills: ["reta"]])

        #expect(CourseResolver.resolve(T.hills, library: library, overrides: [:]) == nil)
        #expect(CourseResolver.lacksHill(T.hills, library: library, overrides: [:]))
    }

    @Test func betweenEqualHillsTheCourseWithTheWarmupInsideWins() {
        let inside = F.climbThenFlat

        #expect(resolve(T.hills, [club, inside], types: [.hills: ["clube", "orla"]])?.course.id == "orla")
        #expect(resolve(T.hills, [inside, club], types: [.hills: ["clube", "orla"]])?.course.id == "orla")
        #expect(resolve(T.hills, [inside], types: [.hills: ["orla"]])?.hill?.outside == nil)
    }

    @Test func orderBetweenCoursesStaysTheSame() {
        let steep = F.climb("Morro", grade: 0.07)

        #expect(resolve(T.hills, [mirante, club], types: [.hills: ["mirante", "clube"]])?.course.id == "clube")
        #expect(resolve(T.hills, [steep, mirante], types: [.hills: ["morro", "mirante"]])?.course.id == "mirante")
        #expect(resolve(T.hills, [steep, club], types: [.hills: ["morro", "clube"]])?.course.id == "clube")
    }

    @Test func courseChosenByHandFollowsTheSameRule() throws {
        let types: [CourseWorkoutType: [String]] = [.hills: ["mirante"]]

        let swapped = try #require(resolve(T.hills, [mirante, club], types: types, overrides: [T.tuesday: .course("clube")]))

        #expect(swapped.source == .override)
        #expect(swapped.hill?.outside == CourseOutsidePart(meters: 3_000, isWarmup: true))
        #expect(CourseRouteText.headline(swapped) == "Aqueça fora do percurso.")
        #expect(resolve(T.hills, [mirante, club], types: types)?.hill?.outside == nil)
        #expect(resolve(T.hills, [mirante, club], types: [.hills: ["clube"]], overrides: [T.tuesday: .course("mirante")])?.hill?.outside == nil)
    }

    @Test func cardSaysToWarmUpOutsideAndWhereToEnd() throws {
        let resolved = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))
        let drawing = CourseRouteDrawing(resolved)

        #expect(CourseRouteText.headline(resolved) == "Aqueça fora do percurso.")
        #expect(CourseRouteText.detail(resolved) == "Ele não tem trecho plano suficiente. Corra 3 km no plano e termine no ponto verde, onde a subida começa. Faça as 8 ali.")
        #expect(CourseRouteText.caption(resolved).hasPrefix("padrão das subidas · "))
        #expect(CourseRouteText.line(resolved) == "Clube · aqueça fora do percurso")
        #expect(CourseHillText.altitudeTitle(variation: drawing.variation, outside: true) == "Altimetria do percurso · 19 m de variação")
        #expect(resolved.hill.map { CourseHillText.value($0.hill) } == "200 m a 5%")
        #expect(resolved.hill.flatMap { CourseHillText.note($0.hill) } == nil)
        #expect(CourseRouteText.altitudeLabel(resolved, variation: drawing.variation, climb: drawing.climb ?? 0).hasPrefix("Altimetria do percurso, com 19 m de variação"))
        #expect(CourseRouteText.fact(resolved).hasSuffix("Aqueça fora do percurso. " + CourseRouteText.detail(resolved)))
    }

    @Test func hillRunCardSaysToRunOutside() throws {
        let resolved = try #require(resolve(F.hillRun, [club], types: [.hillRun: ["clube"]]))

        #expect(CourseRouteText.headline(resolved) == "Faça a rodagem fora do percurso.")
        #expect(CourseRouteText.detail(resolved) == "Ele não tem trecho plano suficiente. Corra 7,8 km no plano e termine no ponto verde, onde a subida começa. Faça as 6 ali.")
        #expect(CourseRouteText.caption(resolved).hasPrefix("padrão da rodagem com subidas · "))
        #expect(resolved.hill.map { CourseHillText.value($0.hill) } == "100 m a 5%")
    }

    @Test func steepHillKeepsItsNote() throws {
        let resolved = try #require(resolve(T.hills, [F.climb(grade: 0.07)], types: [.hills: ["clube"]]))

        #expect(resolved.hill?.outside != nil)
        #expect(resolved.hill.flatMap { CourseHillText.note($0.hill) } == CourseHillText.steepNote)
        #expect(resolved.hill.map { CourseHillText.value($0.hill) } == "200 m a 7%")
    }

    @Test func drawingShowsOnlyTheHillOverTheWholeShortCourse() throws {
        var marked = club
        marked.marks = [CourseMark(id: "agua", kind: .water, meters: 100, lat: club.points[50].lat, lon: club.points[50].lon)]
        let resolved = try #require(resolve(T.hills, [marked], types: [.hills: ["clube"]]))

        let drawing = CourseRouteDrawing(resolved)
        let length = try #require(CourseResolver.measured(marked).last?.distance)

        #expect(drawing.used.first?.distance == 0)
        #expect(abs((drawing.used.last?.distance ?? 0) - 200) < 0.001)
        #expect(drawing.hill == drawing.used)
        #expect(drawing.rest.first?.distance == 0 && drawing.rest.last?.distance == length)
        #expect(drawing.turn == nil && drawing.stop == nil && drawing.finish == nil)
        #expect(drawing.turns.isEmpty)
        #expect(!drawing.showsDirection)
        #expect(drawing.framesRest)
        #expect(drawing.totalMeters == length)
        #expect(drawing.profile.first?.meters == 0 && drawing.profile.last?.meters == length)
        #expect(zip(drawing.profile, drawing.profile.dropFirst()).allSatisfy { $0.meters < $1.meters && $0.altitude < $1.altitude })
        #expect(Int(drawing.variation.rounded()) == 19)
        #expect(drawing.segments.map(\.kind) == [.climb])
        #expect(drawing.marks.isEmpty)
        #expect(drawing.markPositions == CourseMarkPositions())
    }

    @Test func greenPointIsTheFootEvenAwayFromTheStart() throws {
        let ramp = try #require(resolve(T.hills, [F.flatThenClimb], types: [.hills: ["rampa"]]))
        let down = try #require(resolve(T.hills, [F.climb(grade: -0.05)], types: [.hills: ["clube"]]))

        #expect(ramp.hill?.outside != nil)
        #expect(abs((CourseRouteDrawing(ramp).used.first?.distance ?? 0) - 350) < 0.001)
        #expect(abs((CourseRouteDrawing(ramp).used.last?.distance ?? 0) - 550) < 0.001)
        #expect(CourseRouteText.detail(ramp) == "Ele não tem trecho plano suficiente. Corra 3 km no plano e termine no ponto verde, onde a subida começa. Faça as 8 ali.")
        let length = try #require(CourseResolver.measured(down.course).last?.distance)
        #expect(abs((down.hill?.hill.footMeters ?? 0) - length) < 0.001 && abs((down.hill?.hill.topMeters ?? 0) - (length - 200)) < 0.001)
        #expect(CourseRouteDrawing(down).used.first?.distance == length)
        #expect(abs((CourseRouteDrawing(down).used.last?.distance ?? 0) - (length - 200)) < 0.001)
    }

    @Test func longCourseFramesOnlyTheHill() throws {
        let resolved = try #require(resolve(T.hills, [F.longRise], types: [.hills: ["serra"]]))
        let drawing = CourseRouteDrawing(resolved)

        #expect(resolved.hill?.outside != nil)
        #expect((resolved.hill?.hill.footMeters ?? 0) > 1_800)
        #expect(!drawing.framesRest)
        #expect(!drawing.showsDirection)
        #expect(drawing.rest.count > drawing.used.count)
    }

    @Test func stepsShowTheEasyPartOutsideAndTheHillGroup() throws {
        let resolved = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))
        let coursed = CourseResolver.coursed(T.hills, resolved)

        let rows = CourseStructure.rows(coursed, route: resolved.route, bands: [], outside: true)

        #expect(rows.map(\.isHeader) == [false, true, false, false])
        #expect(rows[0].title == "Aquecimento · 3,0 km · fora do percurso, no plano")
        #expect(rows[0].kind == .warmup && rows[0].course == nil)
        #expect(rows[0].detail.hasPrefix("5:20") && rows[0].detail.hasSuffix("5:50"))
        #expect(rows[1].title == "Subidas · 2 passos")
        #expect(rows[2].course == .climb && rows[3].course == .descent)
        #expect(CourseStructure.bars(coursed.steps).first?.course == nil)
        #expect(CourseStructure.bars(coursed.steps).dropFirst().allSatisfy { $0.course != nil })
    }

    @Test func hillRunStepsNameTheEasyRun() throws {
        let resolved = try #require(resolve(F.hillRun, [club], types: [.hillRun: ["clube"]]))

        let rows = CourseStructure.rows(CourseResolver.coursed(F.hillRun, resolved), route: resolved.route, bands: [], outside: true)

        #expect(rows.first?.title == "Rodagem leve · 7,8 km · fora do percurso, no plano")
        #expect(rows.filter(\.isHeader).map(\.title) == ["Subidas · 2 passos"])
    }

    @Test func coursedWorkoutKeepsTheEasyPartUntouched() throws {
        let resolved = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))

        let coursed = CourseResolver.coursed(T.hills, resolved)

        #expect(coursed.steps.count == 3)
        #expect(coursed.steps.first == T.hills.steps.first)
        #expect(coursed.steps.suffix(2).map { $0.course?.kind } == [.climb, .descent])
        #expect(coursed.totalMeters == T.hills.totalMeters)
    }
}

@Suite struct TrainerSendHillOutsideTests {
    private let club = F.climb()

    @Test func watchGetsThePrescribedWarmupAndTheSameSeries() throws {
        let resolved = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))

        let item = try #require(TrainerSendBuilder.runItem(T.hills, thresholdHeartRate: 172, course: resolved))
        let plain = try #require(TrainerSendBuilder.runItem(T.hills, thresholdHeartRate: 172))

        #expect(item.runSteps == plain.runSteps)
        #expect(item.payload == plain.payload)
        #expect(item.courseId == "clube")
        #expect(item.signature != plain.signature)
    }

    @Test func recordKeepsOnlyTheRepeatsForTheAnalysis() throws {
        let resolved = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))

        let targets = try #require(TrainerSendBuilder.runItem(T.hills, course: resolved)?.courseTargets?.targets)

        #expect(targets.count == 16)
        #expect(targets.first?.startMeters == 3_000 && targets.last?.endMeters == 6_200)
        #expect(targets.enumerated().allSatisfy { $1.terrain == ($0.isMultiple(of: 2) ? .climb : .descent) && $1.paceShift == 0 })
    }

    @Test func signatureIsTheSameEveryTimeAndChangesWithTheCourse() throws {
        let outside = try #require(resolve(T.hills, [club], types: [.hills: ["clube"]]))
        let inside = try #require(resolve(T.hills, [F.climbThenFlat], types: [.hills: ["orla"]]))

        let first = try #require(TrainerSendBuilder.runItem(T.hills, course: outside))
        let again = try #require(TrainerSendBuilder.runItem(T.hills, course: resolve(T.hills, [club], types: [.hills: ["clube"]])))

        #expect(first.signature == again.signature)
        #expect(first.courseTargets == again.courseTargets)
        #expect(first.signature != TrainerSendBuilder.runItem(T.hills, course: inside)?.signature)
    }

    @Test func hillRunIsSentWithTheEasyPartInOnePiece() throws {
        let resolved = try #require(resolve(F.hillRun, [club], types: [.hillRun: ["clube"]]))

        let item = try #require(TrainerSendBuilder.runItem(F.hillRun, course: resolved))

        #expect(item.runSteps == TrainerSendBuilder.runSteps(F.hillRun))
        #expect(item.runSteps.count == 2)
        #expect(item.courseTargets?.targets.count == 12)
        #expect(item.courseTargets?.targets.first?.startMeters == 7_800)
    }
}

@Suite struct WatchHillOutsideTests {
    private static let terrainIndex = 6

    @Test func stagesHaveNoTerrainOnTheWarmupAndArrowsOnTheRepeats() throws {
        let day = T.tuesday
        let resolved = try #require(resolve(T.hills, [F.climb()], types: [.hills: ["clube"]]))
        let item = try #require(TrainerSendBuilder.runItem(T.hills, course: resolved))
        let steps = [
            PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 320, slowest: 350)),
            PlannedStep(kind: .other, repeats: 8, children: [PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .recovery, meters: 200)]),
        ]
        let plan = PlannedWorkout(id: 7, day: day.iso, title: T.hills.title, estimatedSeconds: nil, estimatedMeters: 6_200, steps: steps)
        let record = TrainerSentRecord(workoutId: plan.id, signature: item.signature, day: day.iso, kind: .run, courseTargets: item.courseTargets)

        let run = try #require(WatchFaceBuilder.run(plan: plan, workout: T.hills, record: record, today: day))
        let terrains = run.steps.map { $0[Self.terrainIndex] }

        #expect(run.total == 6_200)
        #expect(terrains.count == 17)
        #expect(terrains.first == WatchRunTerrain.none.rawValue)
        #expect(Array(terrains.dropFirst()) == (0..<16).map { ($0.isMultiple(of: 2) ? WatchRunTerrain.climb : .descent).rawValue })
    }
}
