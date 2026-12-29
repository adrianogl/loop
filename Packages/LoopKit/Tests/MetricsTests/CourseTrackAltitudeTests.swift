import Metrics
import Testing

@Suite struct CourseTrackAltitudeTests {
    private let metersPerDegree = 111_194.93

    private func point(_ east: Double, _ north: Double = 0) -> CoursePathPoint {
        CoursePathPoint(lat: north / metersPerDegree, lon: east / metersPerDegree, meters: east)
    }

    private func run(_ easts: [Double], north: Double = 0, altitude: (Double) -> Double) -> [RoutePoint] {
        easts.map { RoutePoint(lat: north / metersPerDegree, lon: $0 / metersPerDegree, altitude: altitude($0)) }
    }

    private func track(from: Double, to: Double) -> [Double] {
        Array(stride(from: from, through: to, by: from < to ? 5 : -5))
    }

    private var path: [CoursePathPoint] { CoursePath.refined([point(0), point(1_000)], every: 10) }

    @Test func refinedKeepsVerticesAndLength() {
        let refined = CoursePath.refined([point(0), point(73), point(130)], every: 50)
        #expect(refined.map(\.meters) == [0, 50, 73, 100, 130])
        #expect(refined.map(\.isSample) == [true, true, false, true, true])
        #expect(refined[2].lon == point(73).lon)
    }

    @Test func refinedCountsAVertexOnTheGridOnce() {
        let refined = CoursePath.refined([point(0), point(50), point(50), point(100)], every: 50)
        #expect(refined.map(\.meters) == [0, 50, 50, 100])
        #expect(refined.map(\.isSample) == [true, true, false, true])
    }

    @Test func coverageIsTheShareOfTheLength() throws {
        let along = run(track(from: 0, to: 575)) { _ in 800 }
        let aside = run(track(from: 575, to: 1_000), north: 90) { _ in 800 }
        let match = try #require(CourseTrackAltitude.match(path, run: along + aside))
        #expect(abs(match.coverage - 0.6) < 0.02)
    }

    @Test func parallelStreetDoesNotCount() {
        #expect(CourseTrackAltitude.match(path, run: run(track(from: 0, to: 1_000), north: 24) { _ in 800 })?.coverage == 1)
        #expect((CourseTrackAltitude.match(path, run: run(track(from: 0, to: 1_000), north: 27) { _ in 800 })?.coverage ?? 0) == 0)
    }

    @Test func longGapIsNotBridged() throws {
        let easts = track(from: 0, to: 200) + track(from: 800, to: 1_000)
        let match = try #require(CourseTrackAltitude.match(path, run: run(easts) { _ in 800 }))
        #expect(match.coverage < 0.5)
    }

    @Test func secondLapDoesNotMixWithTheFirst() throws {
        let out = track(from: 0, to: 1_000).map { east in
            let north = east.truncatingRemainder(dividingBy: 200) < 100 ? 0.0 : 6
            return RoutePoint(lat: north / metersPerDegree, lon: east / metersPerDegree, altitude: 800)
        }
        let back = run(track(from: 1_000, to: 0), north: 3) { _ in 806 }
        let detour = track(from: 0, to: 400).map { RoutePoint(lat: -$0 / metersPerDegree, lon: 1_000 / metersPerDegree, altitude: 803) }
        let match = try #require(CourseTrackAltitude.match(path, run: out + detour + detour.reversed() + back))
        #expect(match.coverage == 1)
        #expect(largestStep(match.altitudes) < 0.1)
    }

    private let side = 1_000.0
    private var lap: Double { 4 * side }

    private func onLoop(_ meters: Double, inset: Double = 0) -> (east: Double, north: Double) {
        let along = meters.truncatingRemainder(dividingBy: lap)
        let rest = along.truncatingRemainder(dividingBy: side)
        switch Int(along / side) {
        case 0: return (rest, inset)
        case 1: return (side - inset, rest)
        case 2: return (side - rest, side - inset)
        default: return (inset, side - rest)
        }
    }

    private var loopPath: [CoursePathPoint] {
        CoursePath.refined((0...4).map { corner in
            let (east, north) = onLoop(Double(corner) * side)
            return CoursePathPoint(lat: north / metersPerDegree, lon: east / metersPerDegree, meters: Double(corner) * side)
        }, every: 10)
    }

    private func loopRun(from start: Double = 0, meters: Double, inset: (Double) -> Double) -> [RoutePoint] {
        stride(from: 0, through: meters, by: 2.5).map { ran in
            let (east, north) = onLoop(start + ran, inset: inset(ran))
            return RoutePoint(lat: north / metersPerDegree, lon: east / metersPerDegree, altitude: 800 + 8 * ran / lap)
        }
    }

    private func largestStep(_ altitudes: [Double?]) -> Double {
        steps(altitudes).max() ?? 0
    }

    private func steps(_ altitudes: [Double?]) -> [Double] {
        let known = altitudes.compactMap { $0 }
        return zip(known, known.dropFirst()).map { abs($1 - $0) }
    }

    @Test func finishNearerThanTheStartMakesNoStep() throws {
        let run = loopRun(meters: lap) { $0 < 100 ? 4 : 0 }
        for run in [run, run.reversed()] {
            let match = try #require(CourseTrackAltitude.match(loopPath, run: run))
            #expect(match.coverage == 1)
            #expect(largestStep(match.altitudes) < 0.1)
        }
    }

    @Test func nearerSecondLapMakesNoStep() throws {
        let run = loopRun(meters: 1.5 * lap) { $0 < lap ? 4 : 0 }
        for run in [run, run.reversed()] {
            let match = try #require(CourseTrackAltitude.match(loopPath, run: run))
            #expect(match.coverage == 1)
            #expect(largestStep(match.altitudes) < 0.1)
        }
    }

    @Test func runStartedElsewhereKeepsASingleStep() throws {
        let match = try #require(CourseTrackAltitude.match(loopPath, run: loopRun(from: 1_500, meters: lap) { _ in 2 }))
        let jumps = steps(match.altitudes).enumerated().filter { $0.element > 0.1 }
        #expect(match.coverage == 1)
        #expect(jumps.count == 1)
        #expect(jumps.allSatisfy { abs($0.element - 8) < 0.2 && abs(Double($0.offset) * 10 - 1_500) <= 30 })
    }

    @Test func secondLapAvoidsTheStepOfARunStartedElsewhere() throws {
        let match = try #require(CourseTrackAltitude.match(loopPath, run: loopRun(from: 1_500, meters: 2 * lap) { $0 < lap ? 0 : 3 }))
        #expect(match.coverage == 1)
        #expect(largestStep(match.altitudes) < 0.1)
    }

    @Test func farRunIsRejectedByItsBounds() {
        let far = run(track(from: 5_000, to: 6_000)) { _ in 800 }
        #expect(!CourseTrackAltitude.mayCover(path, track: far))
        #expect(CourseTrackAltitude.mayCover(path, track: run([0, 1_000]) { _ in 800 }))
        #expect(CourseTrackAltitude.match(path, run: far) == nil)
    }

    @Test func pointsWithoutAltitudeDoNotCount() {
        let run = track(from: 0, to: 1_000).map { RoutePoint(lat: 0, lon: $0 / metersPerDegree) }
        #expect(CourseTrackAltitude.match(path, run: run) == nil)
    }
}
