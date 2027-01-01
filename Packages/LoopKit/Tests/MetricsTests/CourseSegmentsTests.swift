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

@Suite struct CourseSegmentsTests {
    @Test func classifiesByAverageGradeThresholds() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.02), (1_000, 0.01), (1_000, -0.02), (1_000, -0.01)]), kind: .loop, meters: 4_000
        )

        #expect(segments.map(\.kind) == [.climb, .flat, .descent, .flat])
        #expect(segments.map(\.meters).allSatisfy { abs($0 - 1_000) < 1 })
        #expect(abs(segments[0].grade - 0.02) < 0.0001)
    }

    @Test func shortSegmentJoinsNeighborWithClosestGrade() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.0), (200, 0.04), (1_000, 0.03)]), kind: .loop, meters: 2_200
        )

        #expect(segments.map(\.kind) == [.flat, .climb])
        #expect(abs(segments[0].meters - 1_000) < 1)
        #expect(abs(segments[1].meters - 1_200) < 1)
    }

    @Test func segmentOfThreeHundredMetersStaysAndShorterOneIsAbsorbed() {
        let kept = CourseSegments.segments(profile: profile([(1_000, 0.0), (300, -0.04), (1_000, 0.0)]), kind: .loop, meters: 2_300)
        let absorbed = CourseSegments.segments(profile: profile([(1_000, 0.0), (250, -0.04), (1_000, 0.0)]), kind: .loop, meters: 2_250)

        #expect(kept.map(\.kind) == [.flat, .descent, .flat])
        #expect(abs(kept[1].meters - 300) < 1)
        #expect(abs(kept[1].grade + 0.04) < 0.0001)
        #expect(absorbed.map(\.kind) == [.flat])
        #expect(abs(absorbed[0].meters - 2_250) < 1)
    }

    @Test func climbCrestAndDescentStayApartOnTheWayOutAndOnTheWayBack() {
        let course = profile([(1_000, 0.0), (550, 0.06), (350, 0.0), (350, -0.08), (5_750, 0.0)])

        let segments = CourseSegments.segments(profile: course, kind: .pointToPoint, meters: 12_000)

        #expect(segments.map(\.kind) == [.flat, .climb, .flat, .descent, .flat, .flat, .climb, .flat, .descent, .flat])
        #expect(segments.map(\.role) == [.out, .out, .out, .out, .out, .back, .back, .back, .back, .back])
        #expect(zip(segments.map(\.startMeters), [0, 1_000, 1_550, 1_900, 2_250, 6_000, 9_750, 10_100, 10_450, 11_000]).allSatisfy {
            abs($0 - $1) < 1
        })
        #expect(zip(segments.map(\.meters), [1_000, 550, 350, 350, 3_750, 3_750, 350, 350, 550, 1_000]).allSatisfy { abs($0 - $1) < 1 })
        #expect(zip(segments.map(\.grade), [0, 0.06, 0, -0.08, 0, 0, 0.08, 0, -0.06, 0]).allSatisfy { abs($0 - $1) < 0.0001 })
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 12_000) < 1)
    }

    @Test func neighborsOfSameKindFuseAfterJoining() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.0), (200, 0.03), (1_000, 0.0)]), kind: .loop, meters: 2_200
        )

        #expect(segments.count == 1)
        #expect(segments[0].kind == .flat)
        #expect(abs(segments[0].meters - 2_200) < 1)
    }

    @Test func largerMinimumMergesMore() {
        let shape = profile([(600, 0.02), (600, 0.0), (600, -0.02)])

        #expect(CourseSegments.segments(profile: shape, kind: .loop, meters: 1_800).count == 3)
        #expect(CourseSegments.segments(profile: shape, kind: .loop, meters: 1_800, minimumMeters: 800).count < 3)
    }

    @Test func leftoverAfterFullLapsGoesOutAndBack() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.02), (1_000, -0.02)]), kind: .loop, meters: 5_000)

        #expect(segments.map(\.kind) == [.climb, .descent, .climb, .descent, .climb, .descent])
        #expect(segments.map(\.lap) == [0, 0, 1, 1, 2, 3])
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 5_000) < 1)
        #expect(abs(segments[4].startMeters - 4_000) < 1)
        #expect(abs(segments[5].startMeters - 4_500) < 1)
        #expect(abs(segments[5].grade + segments[4].grade) < 0.0001)
    }

    @Test func outAndBackMirrorsTheProfileOnTheWayBack() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .outAndBack, meters: 4_000)

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(segments[2].grade + 0.03) < 0.0001)
        #expect(abs(segments[2].startMeters - 2_000) < 1)
    }

    @Test func shortLoopWorkoutTurnsBackBeforeTheClimb() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (2_000, 0.03)]), kind: .loop, meters: 1_600)

        #expect(segments.map(\.kind) == [.flat, .flat])
        #expect(segments.map(\.lap) == [0, 1])
        #expect(segments.map(\.meters).allSatisfy { abs($0 - 800) < 1 })
    }

    @Test func overrunKeepsTheAltitudeAndJoinsThePreviousSegment() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .loop, meters: 2_080)

        #expect(segments.count == 2)
        #expect(abs(segments[1].meters - 1_080) < 1)
        #expect(segments[1].kind == .climb)
        #expect(abs(segments[1].grade - 0.03 * 1_000 / 1_080) < 0.0001)
        #expect(segments.allSatisfy { $0.lap == 0 })
    }

    @Test func overrunAfterTheWayBackStaysFlat() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .outAndBack, meters: 4_080)

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(segments[3].meters - 1_080) < 1)
        #expect(abs(segments[3].grade) < 0.0001)
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 4_080) < 0.01)
    }

    @Test func shortLeftoverKeepsTheWayOutAndTheWayBackApart() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .loop, meters: 2_150)

        #expect(segments.map(\.kind) == [.flat, .climb, .flat, .flat])
        #expect(segments.map(\.lap) == [0, 0, 1, 2])
        #expect(abs(segments[2].startMeters - 2_000) < 1)
        #expect(segments.suffix(2).allSatisfy { abs($0.meters - 75) < 1 })
    }

    @Test func shortLeftoverUnderASlopeKeepsBothDirections() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.03), (1_000, -0.03)]), kind: .loop, meters: 2_600)

        #expect(segments.map(\.kind) == [.climb, .descent, .climb, .descent])
        #expect(segments.map(\.lap) == [0, 0, 1, 2])
        #expect(segments.suffix(2).allSatisfy { abs($0.meters - 300) < 1 })
        #expect(abs(segments[2].grade - 0.03) < 0.0001)
        #expect(abs(segments[3].grade + 0.03) < 0.0001)
    }

    @Test func veryShortWorkoutKeepsBothDirections() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.03), (1_000, -0.03)]), kind: .loop, meters: 600)

        #expect(segments.map(\.kind) == [.climb, .descent])
        #expect(segments.map(\.lap) == [0, 1])
        #expect(abs(segments[1].grade + 0.03) < 0.0001)
    }

    @Test func shortWorkoutMirrorsFromTheTurn() {
        let segments = CourseSegments.segments(profile: profile([(3_000, 0.0), (2_000, 0.03)]), kind: .outAndBack, meters: 8_000)

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(zip(segments.map(\.startMeters), [0, 3_000, 4_000, 5_000]).allSatisfy { abs($0 - $1) < 1 })
        #expect(zip(segments.map(\.meters), [3_000, 1_000, 1_000, 3_000]).allSatisfy { abs($0 - $1) < 1 })
        #expect(abs(segments[1].grade - 0.03) < 0.0001)
        #expect(abs(segments[2].grade + 0.03) < 0.0001)
    }

    @Test func loopShorterThanTheLapComesBackTheSameWay() {
        let loop = profile([(2_000, 0.02), (2_000, 0.0), (2_000, -0.03), (4_000, 0.005)])

        let segments = CourseSegments.segments(profile: loop, kind: .loop, meters: 8_000)

        #expect(segments.map(\.kind) == [.climb, .flat, .flat, .descent])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(segments[0].grade - 0.02) < 0.0001)
        #expect(abs(segments[3].grade + segments[0].grade) < 0.0001)
        #expect(abs(segments[2].grade + segments[1].grade) < 0.0001)
        #expect(abs(segments[3].startMeters - 6_000) < 1)
    }

    @Test func nearLapStopsBeforeTheStart() {
        let loop = profile([(1_000, 0.0), (1_000, 0.03), (1_000, 0.0), (1_000, -0.03), (1_000, 0.0)])

        let segments = CourseSegments.segments(profile: loop, kind: .loop, meters: 4_600)

        #expect(segments.map(\.kind) == [.flat, .climb, .flat, .descent, .flat])
        #expect(segments.allSatisfy { $0.lap == 0 })
        #expect(abs(segments[4].meters - 600) < 1)
    }

    @Test func cutInterpolatesTheAltitudeAtTheTurn() {
        let sparse: [(distance: Double, altitude: Double)] = [(0, 100), (1_000, 100), (3_000, 160)]

        let segments = CourseSegments.segments(profile: sparse, kind: .outAndBack, meters: 4_000)

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(abs(segments[1].grade - 0.03) < 0.0001)
        #expect(abs(segments[1].meters - 1_000) < 1)
        #expect(abs(segments[2].grade + 0.03) < 0.0001)
    }

    @Test func profileThatDoesNotStartAtZeroIsCutFromItsOwnStart() {
        let shape = profile([(3_000, 0.0), (2_000, 0.03)])
        let shifted = shape.map { (distance: $0.distance + 200, altitude: $0.altitude) }

        let segments = CourseSegments.segments(profile: shifted, kind: .outAndBack, meters: 8_000)

        #expect(segments == CourseSegments.segments(profile: shape, kind: .outAndBack, meters: 8_000))
        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
    }

    @Test func segmentLapIsTheLegOfTheRoute() {
        let loop = profile([(1_000, 0.02), (1_000, -0.02)])
        let route = CourseRoute.plan(kind: .loop, courseMeters: 2_000, workoutMeters: 3_000)

        let segments = CourseSegments.segments(profile: loop, route: route)

        #expect(route.legs.map(\.role) == [.lap, .out, .back])
        #expect(segments.map(\.lap) == [0, 0, 1, 2])
        #expect(segments.map(\.kind) == [.climb, .descent, .climb, .descent])
        #expect(segments == CourseSegments.segments(profile: loop, kind: .loop, meters: 3_000))
    }

    @Test func repeatedLapsHaveTheSameSegments() {
        let loop = profile([(1_000, 0.0), (300, 0.04), (700, 0.0), (1_000, -0.02)])

        let segments = CourseSegments.segments(profile: loop, kind: .loop, meters: 9_000)
        let first = segments.filter { $0.lap == 0 }

        #expect(Set(segments.map(\.lap)) == [0, 1, 2])
        for lap in 1...2 {
            let other = segments.filter { $0.lap == lap }
            #expect(other.map(\.kind) == first.map(\.kind))
            #expect(other.map(\.meters) == first.map(\.meters))
            #expect(other.map(\.grade) == first.map(\.grade))
        }
    }

    @Test func emptyRouteHasNoSegments() {
        let route = CourseRoute(legs: [], finishGap: 0)

        #expect(CourseSegments.segments(profile: profile([(1_000, 0.02)]), route: route).isEmpty)
    }

    @Test func paceShiftIsCappedOnClimbAndDescent() {
        let steep = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.10, kind: .climb, lap: 0)
        let downhill = CourseSegment(startMeters: 0, meters: 1_000, grade: -0.10, kind: .descent, lap: 0)
        let gentle = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.016, kind: .climb, lap: 0)
        let flat = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.01, kind: .flat, lap: 0)

        #expect(CourseSegments.paceShift(center: 300, segment: steep) == 25)
        #expect(CourseSegments.paceShift(center: 300, segment: downhill) == -10)
        #expect(CourseSegments.paceShift(center: 300, segment: flat) == 0)
        let gentleShift = CourseSegments.paceShift(center: 240, segment: gentle)
        #expect(gentleShift > 0 && gentleShift < 25)
    }

    @Test func dampedShiftSeparatesModerateClimbs() {
        let moderate = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.028, kind: .climb, lap: 0)
        let gentle = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.016, kind: .climb, lap: 0)
        let descent = CourseSegment(startMeters: 0, meters: 1_000, grade: -0.024, kind: .descent, lap: 0)

        let moderateShift = CourseSegments.paceShift(center: 300, segment: moderate)
        let gentleShift = CourseSegments.paceShift(center: 300, segment: gentle)

        #expect(moderateShift > 20 && moderateShift < 25)
        #expect(abs(gentleShift - 13) < 1.5)
        #expect(CourseSegments.paceShift(center: 300, segment: descent) == -10)
    }

    @Test func easyLimitLetsSteepClimbPassTheDefaultCap() {
        let steep = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.056, kind: .climb, lap: 0)
        let easy = CourseSegmentsConstants.easyMaximumSlowdown

        let shift = CourseSegments.paceShift(center: 300, segment: steep, maximumSlowdown: easy)

        #expect(abs(shift - 51.5) < 1)
        #expect(CourseSegments.paceShift(center: 300, segment: steep) == 25)
    }

    @Test func easyLimitKeepsGentleClimbAndDescent() {
        let gentle = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.025, kind: .climb, lap: 0)
        let downhill = CourseSegment(startMeters: 0, meters: 1_000, grade: -0.10, kind: .descent, lap: 0)
        let flat = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.01, kind: .flat, lap: 0)
        let easy = CourseSegmentsConstants.easyMaximumSlowdown

        let gentleShift = CourseSegments.paceShift(center: 300, segment: gentle)

        #expect(gentleShift < 25)
        #expect(CourseSegments.paceShift(center: 300, segment: gentle, maximumSlowdown: easy) == gentleShift)
        #expect(CourseSegments.paceShift(center: 300, segment: downhill, maximumSlowdown: easy) == -10)
        #expect(CourseSegments.paceShift(center: 300, segment: flat, maximumSlowdown: easy) == 0)
    }

    @Test func easyLimitStopsAtNinetySeconds() {
        let wall = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.20, kind: .climb, lap: 0)

        #expect(CourseSegmentsConstants.easyMaximumSlowdown == 90)
        #expect(CourseSegments.paceShift(center: 300, segment: wall, maximumSlowdown: CourseSegmentsConstants.easyMaximumSlowdown) == 90)
    }

    @Test func weightedShiftUsesTheGivenLimit() {
        let segments = [
            CourseSegment(startMeters: 0, meters: 1_000, grade: 0.20, kind: .climb, lap: 0),
            CourseSegment(startMeters: 1_000, meters: 1_000, grade: 0.0, kind: .flat, lap: 0),
        ]

        let shift = CourseSegments.paceShift(
            center: 300, from: 900, meters: 200, segments: segments, maximumSlowdown: CourseSegmentsConstants.easyMaximumSlowdown
        )

        #expect(shift == 45)
    }

    @Test func bandKeepsItsWidth() {
        let climb = CourseSegment(startMeters: 0, meters: 1_000, grade: 0.10, kind: .climb, lap: 0)

        let band = CourseSegments.band(low: 290, high: 310, segment: climb)

        #expect(band == CoursePaceBand(low: 315, high: 335))
    }

    @Test func weightedShiftAveragesOverlappingSegments() {
        let segments = [
            CourseSegment(startMeters: 0, meters: 1_000, grade: 0.10, kind: .climb, lap: 0),
            CourseSegment(startMeters: 1_000, meters: 1_000, grade: 0.0, kind: .flat, lap: 0),
        ]

        #expect(CourseSegments.paceShift(center: 300, from: 900, meters: 200, segments: segments) == 12.5)
    }

    @Test func predictedSecondsSumsAdjustedSegments() {
        let segments = [
            CourseSegment(startMeters: 0, meters: 1_000, grade: 0.10, kind: .climb, lap: 0),
            CourseSegment(startMeters: 1_000, meters: 2_000, grade: 0.0, kind: .flat, lap: 0),
            CourseSegment(startMeters: 3_000, meters: 1_000, grade: -0.10, kind: .descent, lap: 0),
        ]

        #expect(CourseSegments.predictedSeconds(segments: segments, pace: 300) == 325 + 600 + 290)
    }

    @Test func emptyProfileHasNoSegments() {
        #expect(CourseSegments.segments(profile: [], kind: .loop, meters: 5_000).isEmpty)
    }

    @Test func pointToPointAlmostTheSizeOfTheCourseUsesOnlyTheCoveredStretch() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.0), (1_000, 0.03), (400, -0.03)]), kind: .pointToPoint, meters: 2_000
        )

        #expect(segments.map(\.kind) == [.flat, .climb])
        #expect(segments.map(\.role) == [.out, .out])
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 2_000) < 1)
    }

    @Test func pointToPointReturnMirrorsTheStretchItComesBack() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.0), (1_000, 0.03), (1_000, -0.03)]), kind: .pointToPoint, meters: 4_000
        )

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(segments.map(\.role) == [.out, .out, .back, .back])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(segments[2].startMeters - 2_000) < 1)
        #expect(abs(segments[2].meters - 1_000) < 1)
        #expect(abs(segments[2].grade + 0.03) < 0.0001)
    }

    @Test func pointToPointShorterThanTheCourseSeparatesTheClimbFromTheDescentOnTheWayBack() {
        let segments = CourseSegments.segments(
            profile: profile([(1_000, 0.0), (1_000, 0.037), (18_000, 0.0)]), kind: .pointToPoint, meters: 12_000
        )

        #expect(segments.map(\.kind) == [.flat, .climb, .flat, .flat, .descent, .flat])
        #expect(segments.map(\.role) == [.out, .out, .out, .back, .back, .back])
        #expect(abs(segments[1].startMeters - 1_000) < 1)
        #expect(abs(segments[1].meters - 1_000) < 1)
        #expect(abs(segments[1].grade - 0.037) < 0.0001)
        #expect(abs(segments[4].startMeters - 10_000) < 1)
        #expect(abs(segments[4].meters - 1_000) < 1)
        #expect(abs(segments[4].grade + 0.037) < 0.0001)
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 12_000) < 1)
    }

    @Test func pointToPointLegsOfTheSameKindDoNotFuseAcrossTheTurn() {
        let segments = CourseSegments.segments(
            profile: profile([(2_000, 0.0)]), kind: .pointToPoint, meters: 3_000
        )

        #expect(segments.map(\.lap) == [0, 1])
        #expect(segments.map(\.kind) == [.flat, .flat])
        #expect(abs(segments[1].startMeters - 1_500) < 1)
    }
}
