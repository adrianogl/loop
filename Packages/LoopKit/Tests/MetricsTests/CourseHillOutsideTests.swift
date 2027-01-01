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

private func hill(
    _ course: [(distance: Double, altitude: Double)], _ kind: CourseKind = .outAndBack, meters: Double = 200, approach: Double = 3_000
) -> CourseHill? {
    CourseSegments.hill(profile: course, kind: kind, hillMeters: meters, approachMeters: approach)
}

@Suite struct CourseHillOutsideTests {
    private let shortClimb = profile([(383, 0.05)])

    @Test(arguments: [CourseKind.loop, .outAndBack, .pointToPoint]) func courseThatOnlyClimbsLeavesTheApproachOutside(kind: CourseKind) throws {
        let found = try #require(hill(shortClimb, kind))

        #expect(found.approachOutside)
        #expect(found.footMeters == 0 && found.topMeters == 200)
        #expect(abs(found.grade - 0.05) < 0.0001)
        #expect(found.isIdeal)
    }

    @Test func hundredMeterWindowAlsoStartsAtTheFoot() throws {
        let found = try #require(hill(shortClimb, meters: 100, approach: 7_800))

        #expect(found.approachOutside)
        #expect(found.footMeters == 0 && found.topMeters == 100)
    }

    @Test func fourHundredFlatMetersKeepTheApproachOnTheCourse() throws {
        let course = profile([(400, 0), (400, 0.05)])
        let found = try #require(hill(course, approach: 2_000))

        #expect(!found.approachOutside)
        #expect(found.footMeters == 400 && found.topMeters == 600)
        #expect(hill(course, approach: 3_000) == nil)
    }

    @Test func flatStretchShorterThanFourHundredMetersDoesNotCount() throws {
        let found = try #require(hill(profile([(350, 0), (400, 0.05)])))

        #expect(found.approachOutside)
        #expect(found.footMeters == 350 && found.topMeters == 550)
    }

    @Test func courseShorterThanFourHundredMetersNeverHasAFlatStretch() throws {
        #expect(!CourseSegments.hasFlatStretch(profile([(383, 0)])))
        #expect(!CourseSegments.hasFlatStretch(profile([(300, 0), (83, 0.05)])))
        #expect(!CourseSegments.hasFlatStretch(shortClimb))
        #expect(!CourseSegments.hasFlatStretch(profile([(350, 0), (400, 0.05)])))
        #expect(CourseSegments.hasFlatStretch(profile([(400, 0), (400, 0.05)])))
        #expect(CourseSegments.hasFlatStretch(profile([(3_000, 0)])))
        #expect(CourseSegments.hasFlatStretch(profile([(300, 0), (300, 0.02), (400, -0.05)])))
        #expect(!CourseSegments.hasFlatStretch([]))

        let found = try #require(hill(profile([(150, 0), (233, 0.05)])))
        #expect(found.approachOutside)
        #expect(found.footMeters == 150 && found.topMeters == 350)
    }

    @Test func flatCourseWithoutAHillStillHasNone() {
        #expect(hill(profile([(383, 0)])) == nil)
        #expect(hill(profile([(383, 0.03)])) == nil)
        #expect(hill(profile([(150, 0.05)])) == nil)
    }

    @Test func climbAgainstTheDrawnDirectionStartsAtTheLowEnd() throws {
        let found = try #require(hill(profile([(383, -0.05)])))

        #expect(found.approachOutside)
        #expect(abs(found.footMeters - 383) < 0.001 && abs(found.topMeters - 183) < 0.001)
        #expect(abs(found.grade - 0.05) < 0.0001)
        #expect(found.meters == 200)
    }

    @Test func hundredMeterWindowAgainstTheDrawnDirectionAlsoTouchesTheEnd() throws {
        let found = try #require(hill(profile([(383, -0.05)]), meters: 100, approach: 7_800))

        #expect(abs(found.footMeters - 383) < 0.001 && abs(found.topMeters - 283) < 0.001)
    }

    @Test func lowestFootWinsOverTheOneCloserToTheStart() throws {
        let found = try #require(hill(profile([(200, 0.05), (150, -0.08), (250, 0.05)])))

        #expect(found.approachOutside)
        #expect(found.footMeters == 350 && found.topMeters == 550)
    }

    @Test func insideTheCourseTheFootCloserToTheStartStillWins() throws {
        let found = try #require(hill(profile([(600, 0), (200, 0.05), (400, -0.02), (200, 0.05), (1_600, 0)])))

        #expect(!found.approachOutside)
        #expect(found.footMeters == 600)
    }

    @Test func steepClimbIsAcceptedUpToEightPercent() throws {
        let strong = try #require(hill(profile([(383, 0.07)])))

        #expect(strong.approachOutside && !strong.isIdeal)
        #expect(abs(strong.grade - 0.07) < 0.0001)
        #expect(hill(profile([(383, 0.09)])) == nil)
    }

    @Test func footDoesNotHaveToFitTheApproach() throws {
        let rising = profile([(5_000, 0.03), (200, 0.05), (800, 0.03)])

        let found = try #require(hill(rising, .loop))

        #expect(found.approachOutside)
        #expect(found.footMeters > 3_000 && found.topMeters == found.footMeters + 200)
        #expect(CourseRoute.toHill(kind: .loop, courseMeters: 6_000, approachMeters: 3_000, footMeters: found.footMeters) == nil)
    }

    @Test func idealClimbStillWinsOverTheSteeperOne() throws {
        let found = try #require(hill(profile([(200, 0.07), (200, 0.05)])))

        #expect(found.approachOutside)
        #expect(found.isIdeal)
        #expect(found.footMeters >= 100)
    }

    @Test func sameProfileGivesTheSameHill() {
        #expect(hill(shortClimb) == hill(shortClimb))
    }
}
