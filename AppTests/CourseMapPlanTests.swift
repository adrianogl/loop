import CoreGraphics
import Foundation
import GarminAPI
import Insights
import Metrics
import Testing
@testable import loop

private typealias F = CourseMapFixtures
private typealias T = CourseTerrainFixtures

@MainActor @Suite struct CourseMapPlanTests {
    @Test func outAndBackSplitsTheStagesByLeg() throws {
        let plan = F.plan(F.course(), F.easy())
        let out = try #require(plan.scenes[.out])
        let back = try #require(plan.scenes[.back])

        #expect(plan.legs == [.whole, .out, .back])
        #expect(out.range == 0...6_000 && back.range == 6_000...12_000)
        #expect(out.stages.map(\.terrain) == [.flat, .climb, .flat])
        #expect(back.stages.map(\.terrain) == [.flat, .descent, .flat])
        #expect(out.stages + back.stages == plan.scenes[.whole]?.stages)
    }

    @Test func climbOfTheWayOutIsADescentOnTheWayBack() throws {
        let plan = F.plan(F.course(), F.easy())
        let out = try #require(plan.scenes[.out])
        let back = try #require(plan.scenes[.back])
        let up = try #require(plan.reading(at: 1_400, in: out))
        let down = try #require(plan.reading(at: 10_600, in: back))

        #expect(up.segment?.kind == .climb && down.segment?.kind == .descent)
        #expect(abs(up.altitude - down.altitude) < 0.1)
        let place = try #require(plan.point(at: 1_400))
        let mirrored = try #require(plan.point(at: 10_600))
        #expect(abs(place.latitude - mirrored.latitude) < 0.00001)
        #expect(plan.reading(at: 6_000, in: out)?.segment?.lap == 0)
        #expect(back.segments.allSatisfy { $0.role == .back })
    }

    @Test func stagesUseThePacesOfTheWorkout() throws {
        let workout = F.easy()
        let resolved = CourseResolver.resolved(F.course(), workout: workout, source: .override)
        let coursed = CourseResolver.coursed(workout, resolved)
        let stages = CourseMapPlan(resolved, workout: coursed).scenes[.whole]?.stages ?? []

        #expect(stages.map(\.pace) == coursed.steps.map { CourseStructure.pace($0) })
        #expect(stages.compactMap { $0.place.range }.map { $0.upperBound - $0.lowerBound } == coursed.steps.map(\.meters))
        #expect(Set(stages.compactMap(\.pace)).count == 3)
    }

    @Test func stageTextsTellTheStretchTheGradeAndTheGain() throws {
        let stages = try #require(F.plan(F.course(), F.easy()).scenes[.whole]?.stages)

        #expect(stages[0].title == "Plano, 0,9 km")
        #expect(stages[0].detail == "km 0,0 a 0,9")
        #expect(stages[1].title.hasPrefix("Subida, "))
        #expect(stages[1].detail.contains("% · +"))
        #expect(stages[4].title.hasPrefix("Descida, "))
        #expect(stages[4].detail.contains("% · −"))
    }

    @Test(arguments: [(CourseKind.loop, 10_000.0, 10_000.0), (.loop, 5_000, 15_000), (.loop, 10_000, 12_000), (.pointToPoint, 10_000, 10_000), (.outAndBack, 3_000, 12_000)])
    func routesWithoutOneOutAndOneBackHaveNoLegs(kind: CourseKind, course: Double, workout: Double) {
        #expect(F.plan(F.course(kind, meters: course), F.easy(workout)).legs == [.whole])
    }

    @Test func marksAreCountedByLeg() throws {
        let plan = F.plan(F.course(marks: [2_000, 400, 3_000]), F.easy())
        let out = try #require(plan.scenes[.out])
        let back = try #require(plan.scenes[.back])

        #expect(CourseMarkText.onTheWay(.crossing, try #require(plan.scenes[.whole]).positions) == "4 no caminho")
        #expect(CourseMarkText.onTheWay(.crossing, out.positions, leg: .out) == "2 na ida")
        #expect(CourseMarkText.onTheWay(.crossing, back.positions, leg: .back) == "2 no retorno")
        #expect(CourseMarkText.onTheWay(.water, back.positions, leg: .back) == "km\u{00A0}10")
        #expect(CourseMarkText.onTheWay(.water, CourseMarkPositions(), leg: .out) == "nenhuma na ida")
        #expect(out.marks.count == 3 && back.marks.count == 3)
    }

    @Test func courseWithoutAltitudeKeepsTheStagesAndHidesTheProfile() throws {
        let plan = F.plan(CourseRouteFixtures.course(kind: .pointToPoint, meters: 18_000, altitude: false), F.easy())
        let model = CourseMapModel(plan: plan)
        let stage = try #require(plan.scenes[.whole]?.stages.first)

        #expect(!plan.hasAltitude && model.cursor == nil && model.reading == nil)
        #expect(stage.terrain == nil && stage.title == "Ritmo constante, 12 km" && stage.detail == "km 0,0 a 12,0")
        #expect(plan.scenes[.out]?.stages == [stage] && plan.scenes[.back]?.stages == [stage])
    }

    @Test func stoppedRestStaysOnTheRepetitionBeforeIt() throws {
        let stages = try #require(F.plan(F.course(.loop, meters: 9_000), T.threshold).scenes[.whole]?.stages)
        let works = stages.filter { $0.kind == .work }

        #expect(!stages.contains { $0.kind == .recovery })
        #expect(works.filter { $0.detail.contains("depois, 1:30 parado") }.count == 2)
        #expect(works.last?.detail.contains("parado") == false)
        #expect(stages.last?.place.range?.upperBound == 9_000)
    }

    @Test func repetitionsWithoutTerrainStayTogether() throws {
        let stages = try #require(F.plan(CourseRouteFixtures.course(meters: 9_000, altitude: false), T.threshold).scenes[.whole]?.stages)

        #expect(stages.map(\.title) == ["Aquecimento, 3 km", "3× Limiar, 2 km"])
        #expect(stages.last?.detail == "km 3,0 a 9,0 · 1:30 parado entre eles")
    }

    @Test func stridesStayInOneStage() throws {
        var workout = F.easy(8_000)
        workout.variant = .strides
        workout.steps = [
            TrainerStep(kind: .steady, meters: 7_400, paceLow: 290, paceHigh: 304),
            TrainerStep(kind: .work, repeats: 6, meters: 100, method: .strides),
            TrainerStep(kind: .recovery, repeats: 5, meters: 0, restSeconds: 60, method: .strides),
        ]
        let stage = try #require(F.plan(F.course(.loop, meters: 8_000), workout).scenes[.whole]?.stages.last)

        #expect(stage.title == "Strides 6 × 100 m")
        #expect(stage.detail == "Plano · km 7,4 a 8,0 · 1:00 parado depois de cada um")
    }

    @Test func hillRepetitionsPointToTheHill() throws {
        let course = T.course("Mirante", meters: 9_500, grades: [(1_200, 1_400, 0.05)])
        let plan = F.plan(course, T.hills)
        let whole = try #require(plan.scenes[.whole])
        let hill = try #require(whole.stages.last)

        #expect(hill.title == "8× Subida, 200 m" && hill.place == .hill(nil))
        #expect(hill.detail == "5,0% · +10 m · desça os 200 m trotando leve ou andando")
        #expect(plan.path(of: hill).count > 1)
        #expect(plan.meters(of: hill, in: whole.range) == 3_000)
        #expect(plan.scenes[.back]?.stages.contains(hill) == false)
    }

    @Test func warmupOutsideTheCourseCannotBeSelected() throws {
        let plan = F.plan(CourseHillOutsideFixtures.climb(), T.hills)
        let model = CourseMapModel(plan: plan)
        let stages = try #require(model.scene?.stages)
        let length = try #require(plan.track.last?.distance)

        #expect(plan.legs == [.whole] && plan.hasAltitude)
        #expect(stages.first?.place == .outside && stages.first?.detail == CourseHillText.outsideStep)
        #expect(stages.last?.place == .hill(0...200))
        model.toggle(stages[0])
        #expect(model.selected == nil)
        model.toggle(stages[1])
        #expect(model.meters == 100)
        #expect(model.scene?.range == 0...length && model.scene?.kilometerPath.isEmpty == true)
    }
}

@MainActor @Suite struct CourseMapModelTests {
    private let model = CourseMapModel(plan: F.plan(F.course(), F.easy()))

    @Test func startsInTheMiddleOfTheFirstClimb() {
        #expect(model.reading?.segment?.kind == .climb)
        #expect(model.leg == .whole && model.selected == nil)
    }

    @Test func changingTheLegKeepsTheSamePlaceOnTheStreet() {
        model.move(to: 1_400)
        model.choose(.back)
        #expect(model.meters == 10_600)
        model.choose(.out)
        #expect(model.meters == 1_400)
        model.choose(.whole)
        #expect(model.meters == 1_400)
    }

    @Test func dragStopsAtTheEndsOfTheLeg() {
        model.choose(.back)
        model.move(to: 0)
        #expect(model.meters == 6_000)
        model.move(to: 99_999)
        #expect(model.meters == 12_000)
    }

    @Test func tappingAStageSelectsAndTappingAgainUndoes() throws {
        let stage = try #require(model.plan.scenes[.whole]?.stages[1])
        let whole = model.framed.count

        model.toggle(stage)
        #expect(model.selected == stage && model.framing.stage == stage.id)
        #expect(model.reading?.segment?.kind == .climb)
        #expect(model.framed.count < whole)
        model.toggle(stage)
        #expect(model.selected == nil && model.framed.count == whole)
    }

    @Test func changingTheLegUndoesTheSelection() throws {
        model.toggle(try #require(model.plan.scenes[.whole]?.stages[1]))
        model.choose(.back)
        #expect(model.selected == nil)
    }

    @Test func voiceOverMovesInRoundSteps() {
        model.move(to: 1_430)
        model.nudge(forward: true)
        #expect(model.meters == 1_500)
        model.nudge(forward: false)
        #expect(model.meters == 1_000)
    }
}

@MainActor @Suite struct CourseMapGeometryTests {
    @Test func ticksFollowTheSizeOfTheLeg() {
        #expect(CourseMapAxis.ticks(0...12_000) == [0, 2_000, 4_000, 6_000, 8_000, 10_000, 12_000])
        #expect(CourseMapAxis.ticks(6_000...12_000) == [6_000, 7_000, 8_000, 9_000, 10_000, 11_000, 12_000])
        #expect(CourseMapAxis.ticks(0...10_100) == [0, 2_000, 4_000, 6_000, 8_000, 10_100])
        #expect(CourseMapAxis.ticks(0...13_600) == [0, 2_000, 4_000, 6_000, 8_000, 10_000, 13_600])
        #expect(CourseMapAxis.ticks(0...383).last == 383)
    }

    @Test func kilometersSkipTheEndsAndTheCrowd() {
        #expect(CourseKilometerMarks.kilometers(from: 0, to: 6_000, pointsPerMeter: 0.1) == [1, 2, 3, 4, 5])
        #expect(CourseKilometerMarks.kilometers(from: 6_000, to: 12_000, pointsPerMeter: 0.1) == [7, 8, 9, 10, 11])
        #expect(CourseKilometerMarks.kilometers(from: 0, to: 12_000, pointsPerMeter: 0.01) == [5, 10])
        #expect(CourseKilometerMarks.kilometers(from: 0, to: 900, pointsPerMeter: 0.1).isEmpty)
    }

    @Test func kilometerMarksStayBesideTheLine() throws {
        let plan = F.plan(F.course(), F.easy())
        let out = CourseKilometerMarks.marks(try #require(plan.scenes[.out]).kilometerPath, avoiding: [], pointsPerMeter: 0.1)
        let back = CourseKilometerMarks.marks(try #require(plan.scenes[.back]).kilometerPath, avoiding: [], pointsPerMeter: 0.1)
        let offset = CourseMapPageConstants.kilometerMarkOffset

        #expect(out.map(\.kilometer) == [1, 2, 3, 4, 5] && back.map(\.kilometer) == [7, 8, 9, 10, 11])
        #expect(out.allSatisfy { abs($0.offset.width - offset) < 0.1 && abs($0.offset.height) < 0.1 })
        #expect(back.allSatisfy { abs($0.offset.width + offset) < 0.1 })
    }

    @Test func kilometerMarksLeaveThePinsFree() throws {
        let path = try #require(F.plan(F.course(), F.easy()).scenes[.out]).kilometerPath
        let pin = try #require(CourseRouteDrawing.point(at: 3_000, path))

        #expect(CourseKilometerMarks.marks(path, avoiding: [pin], pointsPerMeter: 0.1).map(\.kilometer) == [1, 2, 4, 5])
    }

    @Test func shortStagesKeepSomeStreetAround() {
        let points = [GarminCoursePoint(latitude: 0, longitude: 0, altitude: nil, distance: 0), GarminCoursePoint(latitude: 0.0001, longitude: 0, altitude: nil, distance: 11)]
        let frame = CourseMapCanvas.frame(points)
        let long = CourseMapCanvas.frame([points[0], GarminCoursePoint(latitude: 0.1, longitude: 0, altitude: nil, distance: 11_000)])

        #expect(abs(frame.width - frame.height) < 1)
        #expect(frame.height > 1_500 && long.height > frame.height * 10)
    }

    @Test func layoutFollowsTheScreen() {
        let phone = CourseMapPageLayout(size: CGSize(width: 440, height: 860), topInset: 62, bottomInset: 34, isAccessibilitySize: false)
        let sideways = CourseMapPageLayout(size: CGSize(width: 832, height: 419), isAccessibilitySize: false)
        let tablet = CourseMapPageLayout(size: CGSize(width: 1_024, height: 1_322), isAccessibilitySize: false)
        let wide = CourseMapPageLayout(size: CGSize(width: 1_366, height: 980), isAccessibilitySize: false)
        let large = CourseMapPageLayout(size: CGSize(width: 1_024, height: 1_322), isAccessibilitySize: true)

        #expect(!phone.isSideBySide && !phone.hasTwoColumns && phone.mapHeight < 440)
        #expect(sideways.isSideBySide && sideways.panelWidth < 380)
        #expect(!tablet.isSideBySide && tablet.hasTwoColumns)
        #expect(wide.isSideBySide && wide.panelWidth == 460)
        #expect(!large.hasTwoColumns && large.mapHeight < tablet.mapHeight)
    }
}
