import Foundation
import Testing
@testable import Metrics

private let originLat = 10.0
private let originLon = 20.0
private let metersPerLatDegree = 111_195.0

private func point(east: Double, north: Double) -> RoutePoint {
    RoutePoint(
        lat: originLat + north / metersPerLatDegree,
        lon: originLon + east / (metersPerLatDegree * cos(originLat * .pi / 180)),
        altitude: 5
    )
}

private func line(from start: (Double, Double), to end: (Double, Double), step: Double = 10) -> [RoutePoint] {
    let length = hypot(end.0 - start.0, end.1 - start.1)
    let count = Int(length / step)
    return (1...count).map { index in
        let t = Double(index) / Double(count)
        return point(east: start.0 + (end.0 - start.0) * t, north: start.1 + (end.1 - start.1) * t)
    }
}

private func rectangleLap(east offset: Double = 0) -> [RoutePoint] {
    line(from: (offset, 0), to: (offset + 800, 0)) + line(from: (offset + 800, 0), to: (offset + 800, 500))
        + line(from: (offset + 800, 500), to: (offset, 500)) + line(from: (offset, 500), to: (offset, 0))
}

@Suite struct RouteMatchTests {
    @Test func detectsThreeLapsAfterApproach() {
        let approach = [point(east: 0, north: -400)] + line(from: (0, -400), to: (0, 0))
        let route = approach + rectangleLap() + rectangleLap() + rectangleLap()

        let detection = RouteMatch.laps(in: route)

        #expect(detection.repeated)
        #expect(detection.laps.count == 3)
        #expect(abs((detection.approach?.meters ?? 0) - 400) < 15)
        #expect(detection.laps.allSatisfy { abs($0.meters - 2_600) < 20 })
        #expect(detection.similar)
    }

    @Test func lapsOfDifferentLengthAreNotSimilar() {
        let shortcut = line(from: (0, 0), to: (500, 0)) + line(from: (500, 0), to: (500, 500))
            + line(from: (500, 500), to: (0, 500)) + line(from: (0, 500), to: (0, 0))
        let route = [point(east: 0, north: 0)] + rectangleLap() + shortcut

        let detection = RouteMatch.laps(in: route)

        #expect(detection.laps.count == 2)
        #expect(!detection.similar)
    }

    @Test func straightRouteIsOneWholeActivity() {
        let route = [point(east: 0, north: 0)] + line(from: (0, 0), to: (0, 3_000))

        let detection = RouteMatch.laps(in: route)

        #expect(!detection.repeated)
        #expect(detection.approach == nil)
        #expect(detection.laps.count == 1)
        #expect(abs(detection.laps[0].meters - 3_000) < 5)
    }

    @Test func routeOnLoopCourseMatchesFromAnyStart() {
        let course = [point(east: 0, north: 0)] + rectangleLap()
        let lap = rectangleLap()
        let fromMiddle = Array(lap[100...]) + Array(lap[..<100])

        #expect(RouteMatch.matches(route: lap + lap, course: course))
        #expect(RouteMatch.matches(route: fromMiddle, course: course))
    }

    @Test func shiftedRouteDoesNotMatch() {
        let course = [point(east: 0, north: 0)] + rectangleLap()

        #expect(!RouteMatch.matches(route: rectangleLap(east: 120), course: course))
    }

    @Test func outAndBackCourseNeedsStartNearItsBeginning() {
        let course = [point(east: 0, north: 0)] + line(from: (0, 0), to: (0, 3_000))
        let forward = [point(east: 0, north: 0)] + line(from: (0, 0), to: (0, 2_000))
        let fromTheEnd = [point(east: 0, north: 3_000)] + line(from: (0, 3_000), to: (0, 1_000))

        #expect(!RouteMatch.isLoop(course))
        #expect(RouteMatch.matches(route: forward, course: course))
        #expect(!RouteMatch.matches(route: fromTheEnd, course: course))
    }

    @Test func loopClosesNearItsStart() {
        #expect(RouteMatch.isLoop([point(east: 0, north: 0)] + rectangleLap()))
    }
}
