import Testing
@testable import WorkoutAnalysis

@Suite struct WorkoutFormatTests {
    @Test func blockDistanceUsesKilometersFromOneThousandMeters() {
        #expect(WorkoutFormat.blockDistance(10_400) == "10,4 km")
        #expect(WorkoutFormat.blockDistance(2_000) == "2 km")
        #expect(WorkoutFormat.blockDistance(1_000) == "1 km")
        #expect(WorkoutFormat.blockDistance(1_500) == "1,5 km")
        #expect(WorkoutFormat.blockDistance(400) == "400 m")
        #expect(WorkoutFormat.blockDistance(100) == "100 m")
        #expect(WorkoutFormat.blockDistance(999.7) == "1 km")
    }
}
