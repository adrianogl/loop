import Foundation
import Metrics
import Testing
@testable import loop

@Suite struct CourseRouteDrawingTests {
    private func drawing(_ kind: CourseKind = .loop, course: Double, workout: Double, altitude: Bool = true) -> CourseRouteDrawing {
        CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(kind: kind, meters: course, altitude: altitude), meters: workout))
    }

    @Test func shortWorkoutUsesTheStartAndLeavesTheRest() {
        let drawing = drawing(course: 18_210, workout: 8_000)

        #expect(abs((drawing.used.last?.distance ?? 0) - 4_000) < 1)
        #expect(abs((drawing.rest.first?.distance ?? 0) - 4_000) < 1)
        #expect(abs((drawing.rest.last?.distance ?? 0) - 18_210) < 1)
        #expect(drawing.turn == drawing.used.last)
        #expect(abs((drawing.usedSegments.last?.endMeters ?? 0) - 4_000) < 1)
        #expect(abs((drawing.segments.last?.endMeters ?? 0) - 8_000) < 1)
    }

    @Test func fullLapHasNoTurnAndNoRest() {
        let exact = drawing(course: 10_000, workout: 10_000)
        let near = drawing(course: 18_210, workout: 18_000)

        #expect(exact.turn == nil && exact.rest.isEmpty)
        #expect(near.turn == nil && !near.rest.isEmpty)
    }

    @Test func leftoverAfterTheLapMarksItsOwnTurn() {
        let drawing = drawing(course: 18_210, workout: 20_000)

        #expect(drawing.rest.isEmpty)
        #expect(abs((drawing.turn?.distance ?? 0) - 895) < 1)
        #expect(drawing.turns.count == 1)
        #expect(abs((drawing.turns.first ?? 0) - 19_105) < 1)
    }

    @Test func altitudeIsMirroredOnTheWayBackAndCoversTheWorkout() {
        let drawing = drawing(course: 18_210, workout: 8_000)
        let count = drawing.profile.count

        #expect(drawing.profile.first?.meters == 0)
        #expect(abs((drawing.profile.last?.meters ?? 0) - 8_000) < 1)
        #expect((0..<count).allSatisfy { abs(drawing.profile[$0].altitude - drawing.profile[count - 1 - $0].altitude) < 0.001 })
        #expect(zip(drawing.profile, drawing.profile.dropFirst()).allSatisfy { $0.meters <= $1.meters })
    }

    @Test func climbOfAFullLapIsTheClimbOfTheCourse() throws {
        let course = CourseRouteFixtures.course(meters: 10_000)
        let climb = try #require(drawing(course: 10_000, workout: 10_000).climb)

        #expect(abs(climb - CourseResolver.climbed(CourseResolver.measured(course))) < 0.001)
        #expect(abs((drawing(course: 10_000, workout: 20_000).climb ?? 0) - 2 * climb) < 0.001)
    }

    @Test func courseWithoutAltitudeKeepsTheMapAndHidesTheClimb() {
        let drawing = drawing(course: 18_210, workout: 8_000, altitude: false)

        #expect(drawing.used.count > 1 && drawing.turn != nil)
        #expect(drawing.profile.isEmpty && drawing.climb == nil)
    }

    @Test func manyLapsStayLightToDraw() {
        let drawing = drawing(course: 400, workout: 20_000)

        #expect(drawing.chartProfile.count <= CourseConstants.altitudeSamples)
        #expect(abs((drawing.chartProfile.last?.meters ?? 0) - 20_000) < 1)
    }

    @Test func shortLeftoverKeepsTheStartMarkerFree() {
        let short = CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(meters: 9_890), meters: 10_000))
        let long = CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(meters: 18_210), meters: 20_000))
        let tiny = CourseRouteDrawing(CourseRouteFixtures.resolved(CourseRouteFixtures.course(kind: .outAndBack, meters: 200), meters: 400))

        #expect(short.turn == nil)
        #expect(short.turns.count == 1)
        #expect(long.turn != nil)
        #expect(tiny.turn != nil)
    }
}
