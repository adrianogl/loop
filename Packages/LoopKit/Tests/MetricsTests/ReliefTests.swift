@testable import Metrics
import Testing

@Suite struct ReliefTests {
    @Test func decodesMeters() {
        #expect(ReliefTile.meters(red: 131, green: 32, blue: 0) == 800)
        #expect(ReliefTile.meters(red: 128, green: 0, blue: 0) == 0)
        #expect(ReliefTile.meters(red: 128, green: 0, blue: 128) == 0.5)
    }

    @Test func spikeDisappears() {
        var altitudes = Array(repeating: 800.0, count: 41)
        altitudes[20] = 830
        #expect(ReliefFilter.filtered(altitudes) == Array(repeating: 800, count: 41))
    }

    @Test func spikeAtTheStartDisappears() {
        var altitudes = Array(repeating: 800.0, count: 41)
        altitudes[0] = 830
        #expect(ReliefFilter.filtered(altitudes) == Array(repeating: 800, count: 41))
    }

    @Test func steadyClimbSurvives() {
        let filtered = ReliefFilter.filtered((0..<41).map { 800 + Double($0) * 50 * 0.03 })
        let slope = (filtered[30] - filtered[10]) / (20 * 50) * 100
        #expect(abs(slope - 3) <= 0.1)
    }

    @Test func stepBecomesARamp() {
        let filtered = ReliefFilter.filtered(Array(repeating: 800, count: 20) + Array(repeating: 811, count: 21))
        let ramp = (801...810).map(Double.init)
        #expect(filtered == Array(repeating: 800, count: 15) + ramp + Array(repeating: 811, count: 16))
    }

    @Test func shortClimbKeepsItsGain() throws {
        let filtered = ReliefFilter.filtered((0..<9).map { 800 + Double($0) * 50 * 0.05 })
        #expect(try #require(filtered.last) - filtered[0] >= 16)
        #expect(abs((filtered[6] - filtered[2]) / 200 * 100 - 5) <= 0.1)
    }

    @Test func spikeInAShortCourseDisappears() {
        var altitudes = Array(repeating: 800.0, count: 9)
        altitudes[4] = 830
        #expect(ReliefFilter.filtered(altitudes) == Array(repeating: 800, count: 9))
    }

    @Test(arguments: [(0, 3), (9, 3), (15, 5), (21, 7), (24, 7), (33, 11), (400, 11)])
    func windowFollowsTheCourseLength(samples: Int, window: Int) {
        #expect(ReliefFilter.window(samples: samples) == window)
    }

    @Test func shortSeriesKeepsItsSize() {
        #expect(ReliefFilter.filtered([]).isEmpty)
        #expect(ReliefFilter.filtered([800]) == [800])
        #expect(ReliefFilter.filtered([800, 800, 800]) == [800, 800, 800])
    }

    @Test func pixelIsGlobalAtZoomTwelve() {
        let origin = ReliefTile.pixel(lat: 0, lon: 0)
        #expect(abs(origin.x - 524_288) < 1e-6)
        #expect(abs(origin.y - 524_288) < 1e-6)
        let east = ReliefTile.pixel(lat: 45, lon: 90)
        #expect(abs(east.x - 786_432) < 1e-6)
        #expect(abs(east.y - 377_199.04) < 0.01)
    }

    @Test func pixelCenterUsesASinglePixel() throws {
        let degreesPerPixel = 360.0 / 1_048_576
        let pixels = ReliefTile.neighbors(lat: 0, lon: 10.5 * degreesPerPixel)
        #expect(abs(pixels.reduce(0) { $0 + $1.weight } - 1) < 1e-9)
        let heaviest = pixels.filter { $0.weight > 0.01 }
        #expect(heaviest.map(\.column) == [10, 10])
        #expect(heaviest.map(\.row).sorted() == [0, 255])
        #expect(heaviest.allSatisfy { abs($0.weight - 0.5) < 1e-6 })
    }

    @Test func tileEdgeReachesTheNextTile() {
        let pixels = ReliefTile.neighbors(lat: 0, lon: 0).filter { $0.weight > 0.01 }
        #expect(Set(pixels.map(\.tile)) == [
            ReliefTile(x: 2_047, y: 2_047), ReliefTile(x: 2_048, y: 2_047), ReliefTile(x: 2_047, y: 2_048), ReliefTile(x: 2_048, y: 2_048),
        ])
        #expect(pixels.allSatisfy { abs($0.weight - 0.25) < 1e-6 })
    }
}
