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

    @Test func loopRepeatsWithPartialLastLap() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.02), (1_000, -0.02)]), kind: .loop, meters: 5_000)

        #expect(segments.map(\.kind) == [.climb, .descent, .climb, .descent, .climb])
        #expect(segments.map(\.lap) == [0, 0, 1, 1, 2])
        #expect(abs(segments.reduce(0) { $0 + $1.meters } - 5_000) < 1)
        #expect(abs(segments[4].startMeters - 4_000) < 1)
    }

    @Test func outAndBackMirrorsTheProfileOnTheWayBack() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .outAndBack, meters: 4_000)

        #expect(segments.map(\.kind) == [.flat, .climb, .descent, .flat])
        #expect(segments.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(segments[2].grade + 0.03) < 0.0001)
        #expect(abs(segments[2].startMeters - 2_000) < 1)
    }

    @Test func shortWorkoutUsesTheStartOfTheCourse() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (2_000, 0.03)]), kind: .loop, meters: 1_600)

        #expect(segments.map(\.kind) == [.flat, .climb])
        #expect(abs(segments[1].meters - 600) < 1)
        #expect(segments.allSatisfy { $0.lap == 0 })
    }

    @Test func shortTailIsAbsorbedByPreviousSegment() {
        let segments = CourseSegments.segments(profile: profile([(1_000, 0.0), (1_000, 0.03)]), kind: .loop, meters: 2_150)

        #expect(segments.count == 2)
        #expect(abs(segments[1].meters - 1_150) < 1)
        #expect(segments[1].kind == .climb)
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
}
