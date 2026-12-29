import Foundation
import Testing
@testable import Metrics

@Suite struct CourseReductionTests {
    private let metersPerDegree = PlaneProjection.metersPerDegree

    private func point(_ east: Double, _ north: Double, altitude: Double? = nil) -> RoutePoint {
        RoutePoint(lat: north / metersPerDegree, lon: east / metersPerDegree, altitude: altitude)
    }

    private func length(_ points: [RoutePoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { $0 + haversine(($1.0.lat, $1.0.lon), ($1.1.lat, $1.1.lon)) }
    }

    private func windingLoop(count: Int) -> [RoutePoint] {
        (0...count).map { index in
            let angle = Double(index) / Double(count) * 2 * .pi
            let radius = 2_900 + 160 * sin(angle * 12)
            return point(radius * cos(angle), radius * sin(angle), altitude: 700 + 25 * sin(angle * 9))
        }
    }

    @Test func shortPathsStayWhole() {
        let points = [point(0, 0), point(100, 0), point(100, 100)]

        #expect(CourseReduction.indices(points, limit: 3) == [0, 1, 2])
        #expect(CourseReduction.indices([], limit: 3).isEmpty)
    }

    @Test func longLoopKeepsItsLength() {
        let points = windingLoop(count: 4_000)
        let whole = length(points)

        let kept = CourseReduction.indices(points, limit: 500)

        #expect(whole > 20_000)
        #expect(kept.count <= 500)
        #expect(kept.first == 0)
        #expect(kept.last == 4_000)
        #expect(kept == kept.sorted())
        #expect(abs(length(kept.map { points[$0] }) - whole) <= whole * 0.001)
    }

    @Test func cornersSurvive() {
        let side = (0..<300).map { point(Double($0) * 10, 0) }
        let up = (0..<300).map { point(3_000, Double($0) * 10) }
        let points = side + up

        #expect(CourseReduction.indices(points, limit: 3) == [0, 300, 599])
    }

    @Test func hillOnAStraightLineSurvives() {
        let points = (0...100).map { point(Double($0) * 50, 0, altitude: $0 == 40 ? 60 : 0) }

        let kept = CourseReduction.indices(points, limit: 5)

        #expect(kept.contains(40))
    }

    @Test func spurOnAStraightLineSurvives() {
        let there = (0...100).map { point(Double($0) * 10, 0) }
        let back = (1...50).map { point(1_000 - Double($0) * 10, 0) }
        let on = (1...150).map { point(500, Double($0) * 10) }
        let points = there + back + on

        let kept = CourseReduction.indices(points, limit: 6)

        #expect(kept.contains(100))
        #expect(abs(length(kept.map { points[$0] }) - length(points)) < 1)
    }
}
