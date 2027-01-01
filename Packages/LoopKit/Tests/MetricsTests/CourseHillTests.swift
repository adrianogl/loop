import Foundation
import Testing
@testable import Metrics

private func profile(_ legs: [(meters: Double, grade: Double)]) -> [(distance: Double, altitude: Double)] {
    var points: [(distance: Double, altitude: Double)] = [(0, 100)]
    for leg in legs {
        let start = points[points.count - 1]
        let count = Int(leg.meters / 10)
        for index in 1...count {
            let distance = Double(index) * leg.meters / Double(count)
            points.append((start.distance + distance, start.altitude + distance * leg.grade))
        }
    }
    return points
}

private func stretch(_ start: Double, _ meters: Double) -> CourseStretchRange {
    CourseStretchRange(startMeters: start, meters: meters)
}

private func uneven(
    _ profile: [(distance: Double, altitude: Double)], _ kind: CourseKind, workout: Double, _ stretches: [CourseStretchRange]
) -> Double? {
    CourseSegments.unevenMeters(
        profile: profile, route: CourseSegments.route(profile: profile, kind: kind, meters: workout), stretches: stretches
    )
}

@Suite struct CourseUnevenMetersTests {
    @Test func climbOnTheWayOutCountsAsDescentOnTheWayBack() throws {
        let course = profile([(2_000, 0), (1_000, 0.03)])

        #expect(try abs(#require(uneven(course, .outAndBack, workout: 6_000, [stretch(3_000, 1_000)])) - 1_000) < 1)
        #expect(try abs(#require(uneven(course, .outAndBack, workout: 6_000, [stretch(0, 2_000)]))) < 1)
        #expect(try abs(#require(uneven(course, .outAndBack, workout: 6_000, [stretch(1_500, 1_000), stretch(4_000, 2_000)])) - 500) < 1)
    }

    @Test func leftoverAfterTheLapGoesOutAndBackFromTheStart() throws {
        let course = profile([(1_000, 0), (1_000, 0.03), (1_000, 0), (1_000, -0.03), (1_000, 0)])

        #expect(try abs(#require(uneven(course, .loop, workout: 7_000, [stretch(5_000, 2_000)]))) < 1)
        #expect(try abs(#require(uneven(course, .loop, workout: 7_000, [stretch(1_000, 1_000)])) - 1_000) < 1)
    }

    @Test func pointToPointStopsBeforeTheFinish() throws {
        let course = profile([(2_000, 0), (1_000, 0.03)])

        #expect(try abs(#require(uneven(course, .pointToPoint, workout: 2_500, [stretch(1_500, 1_000)])) - 500) < 1)
    }

    @Test func workoutLongerThanThePointToPointTurnsAtHalfAndComesBackMirrored() throws {
        let course = profile([(2_000, 0), (1_000, 0.03)])

        #expect(try abs(#require(uneven(course, .pointToPoint, workout: 5_000, [stretch(2_000, 1_500)])) - 1_000) < 1)
        #expect(try abs(#require(uneven(course, .pointToPoint, workout: 5_000, [stretch(3_500, 1_500)]))) < 1)
    }

    @Test func workoutShorterThanThePointToPointTurnsBeforeTheClimb() throws {
        let course = profile([(2_000, 0), (1_000, 0.03)])

        #expect(try abs(#require(uneven(course, .pointToPoint, workout: 2_000, [stretch(1_000, 1_000)]))) < 1)
    }

    @Test func courseWithoutAltitudeCannotBeMeasured() {
        #expect(uneven([], .loop, workout: 5_000, [stretch(0, 1_000)]) == nil)
        #expect(uneven([(0, 10)], .loop, workout: 5_000, [stretch(0, 1_000)]) == nil)
    }

    @Test func flatCourseHasNoUnevenMeters() {
        #expect(uneven(profile([(5_000, 0)]), .loop, workout: 10_000, [stretch(3_000, 7_000)]) == 0)
    }
}

@Suite struct CourseHillTests {
    @Test func findsTheClimbInTheDrawnDirection() throws {
        let course = profile([(1_000, 0), (200, 0.05), (1_800, 0)])

        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000))

        #expect(hill.footMeters == 1_000 && hill.topMeters == 1_200)
        #expect(abs(hill.grade - 0.05) < 0.0001)
        #expect(hill.meters == 200)
        #expect(hill.isIdeal)
    }

    @Test func findsTheClimbAgainstTheDrawnDirection() throws {
        let course = profile([(1_000, 0), (200, -0.05), (1_800, 0)])

        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000))

        #expect(hill.footMeters == 1_200 && hill.topMeters == 1_000)
        #expect(abs(hill.grade - 0.05) < 0.0001)
        #expect(hill.meters == 200)
    }

    @Test func stepOfTenPercentNextToFlatGroundIsRejected() {
        let course = profile([(1_000, 0), (100, 0.10), (1_900, 0)])

        #expect(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 100, approachMeters: 3_000) == nil)
    }

    @Test func steeperClimbUpToEightPercentIsAcceptedWithoutBeingIdeal() throws {
        let strong = try #require(CourseSegments.hill(
            profile: profile([(1_000, 0), (200, 0.07), (1_800, 0)]), kind: .outAndBack, hillMeters: 200, approachMeters: 3_000
        ))

        #expect(abs(strong.grade - 0.07) < 0.0001)
        #expect(!strong.isIdeal)
        #expect(CourseSegments.hill(
            profile: profile([(1_000, 0), (200, 0.09), (1_800, 0)]), kind: .outAndBack, hillMeters: 200, approachMeters: 3_000
        ) == nil)
        #expect(CourseSegments.hill(
            profile: profile([(1_000, 0), (200, 0.03), (1_800, 0)]), kind: .outAndBack, hillMeters: 200, approachMeters: 3_000
        ) == nil)
    }

    @Test func idealClimbWinsOverACloserSteeperOne() throws {
        let course = profile([(500, 0), (200, 0.07), (300, 0), (200, 0.05), (1_800, 0)])

        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000))

        #expect(hill.footMeters == 1_000)
        #expect(hill.isIdeal)
    }

    @Test func betweenEqualClimbsTheFootCloserToTheStartWins() throws {
        let course = profile([(600, 0), (200, 0.05), (400, 0), (200, 0.05), (1_600, 0)])

        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000))

        #expect(hill.footMeters == 600)
    }

    @Test func longClimbUsesTheWindowAtItsFoot() throws {
        let course = profile([(1_000, 0), (600, 0.05), (1_400, 0)])

        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 100, approachMeters: 3_000))

        #expect(hill.footMeters == 1_000 && hill.topMeters == 1_100)
    }

    @Test func footBeyondTheApproachIsRejected() {
        let course = profile([(4_000, 0), (200, 0.05), (800, 0)])

        #expect(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: course, kind: .loop, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: course, kind: .pointToPoint, hillMeters: 200, approachMeters: 3_000) == nil)
    }

    @Test func turnOutsideTheCourseIsRejected() {
        let course = profile([(1_500, 0), (200, 0.05), (300, 0)])

        #expect(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: course, kind: .loop, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: 200, approachMeters: 2_500) != nil)
    }

    @Test func courseWithoutAltitudeHasNoHill() {
        #expect(CourseSegments.hill(profile: [], kind: .loop, hillMeters: 200, approachMeters: 3_000) == nil)
        #expect(CourseSegments.hill(profile: profile([(3_000, 0)]), kind: .loop, hillMeters: 200, approachMeters: 3_000) == nil)
    }
}

@Suite struct CourseRouteToHillTests {
    private func legs(_ route: CourseRoute) -> [[Double]] {
        route.legs.map { [$0.from, $0.to] }
    }

    @Test func goesPastTheFootAndComesBackToIt() throws {
        let route = try #require(CourseRoute.toHill(kind: .loop, courseMeters: 5_000, approachMeters: 3_000, footMeters: 1_000))

        #expect(legs(route) == [[0, 2_000], [2_000, 1_000]])
        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(route.legs.reduce(0.0) { $0 + $1.meters } == 3_000)
        #expect(route.finishGap == 1_000)
        #expect(route.turns == [2_000])
    }

    @Test func approachOfTheSizeOfTheFootHasNoTurn() throws {
        let route = try #require(CourseRoute.toHill(kind: .outAndBack, courseMeters: 5_000, approachMeters: 3_000, footMeters: 3_000))

        #expect(legs(route) == [[0, 3_000]])
        #expect(route.turns.isEmpty)
        #expect(route.finishGap == 3_000)
    }

    @Test func outAndBackRepeatsFullRoundsBeforeTheLastTurn() throws {
        let route = try #require(CourseRoute.toHill(kind: .outAndBack, courseMeters: 1_000, approachMeters: 3_000, footMeters: 400))

        #expect(legs(route) == [[0, 1_000], [1_000, 0], [0, 700], [700, 400]])
        #expect(route.legs.map(\.role) == [.out, .back, .out, .back])
        #expect(route.legs.reduce(0.0) { $0 + $1.meters } == 3_000)
    }

    @Test func loopUsesTheFewestFullLaps() throws {
        let route = try #require(CourseRoute.toHill(kind: .loop, courseMeters: 2_000, approachMeters: 6_800, footMeters: 500))

        #expect(legs(route) == [[0, 2_000], [0, 2_000], [0, 1_650], [1_650, 500]])
        #expect(route.legs.map(\.role) == [.lap, .lap, .out, .back])
        #expect(abs(route.legs.reduce(0.0) { $0 + $1.meters } - 6_800) < 0.001)
        #expect(route.positions(of: 0) == [0, 2_000, 4_000])
    }

    @Test func pointToPointTurnsAtTheFinish() throws {
        let route = try #require(CourseRoute.toHill(kind: .pointToPoint, courseMeters: 2_000, approachMeters: 3_000, footMeters: 1_000))

        #expect(legs(route) == [[0, 2_000], [2_000, 1_000]])
    }

    @Test func footAtTheFarEndIsReachedWithoutTurning() throws {
        let route = try #require(CourseRoute.toHill(kind: .outAndBack, courseMeters: 2_000, approachMeters: 6_000, footMeters: 2_000))

        #expect(legs(route) == [[0, 2_000], [2_000, 0], [0, 2_000]])
        #expect(route.turns == [2_000])
        #expect(CourseRoute.toHill(kind: .outAndBack, courseMeters: 2_000, approachMeters: 3_000, footMeters: 2_000) == nil)
    }

    @Test func impossibleApproachesHaveNoRoute() {
        #expect(CourseRoute.toHill(kind: .loop, courseMeters: 5_000, approachMeters: 3_000, footMeters: 4_000) == nil)
        #expect(CourseRoute.toHill(kind: .loop, courseMeters: 2_000, approachMeters: 3_000, footMeters: 1_500) == nil)
        #expect(CourseRoute.toHill(kind: .loop, courseMeters: 2_000, approachMeters: 3_000, footMeters: 2_500) == nil)
        #expect(CourseRoute.toHill(kind: .loop, courseMeters: 0, approachMeters: 3_000, footMeters: 0) == nil)
    }
}
