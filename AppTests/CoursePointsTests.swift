import Testing
@testable import loop

@Suite struct CoursePointsTests {
    @Test func findsClimbsAboveTwoPercentOverFourHundredMeters() {
        var profile: [GPXPoint] = (0...70).map { GPXPoint(distance: Double($0) * 100, altitude: 800) }
        for index in 30...36 { profile[index] = GPXPoint(distance: Double(index) * 100, altitude: 800 + Double(index - 29) * 3) }
        for index in 37...70 { profile[index] = GPXPoint(distance: Double(index) * 100, altitude: 821) }

        let climbs = CoursePointsBuilder.climbs(profile)

        #expect(climbs.count == 1)
        #expect(climbs.first?.startKm == 2.9)
        #expect(climbs.first?.gain == 21)
    }

    @Test func raceGelsFollowTheSameDoseAsTraining() {
        #expect(CoursePointsBuilder.gels(distance: 21_097.5, targetSeconds: 5_400, gramsPerGel: 20) == [8, 12, 17])
        #expect(CoursePointsBuilder.gels(distance: 10_000, targetSeconds: 3_000, gramsPerGel: 20).isEmpty)
        #expect(CoursePointsBuilder.gels(distance: 21_097.5, targetSeconds: nil, gramsPerGel: 20).isEmpty)
        let marathon = CoursePointsBuilder.gels(distance: 42_195, targetSeconds: 12_600, gramsPerGel: 20)
        #expect((6...10).contains(marathon.count))
    }

    @Test func parsesWaterStops() {
        #expect(CoursePointsBuilder.water("15, 5,10") == [5, 10, 15])
    }
}
