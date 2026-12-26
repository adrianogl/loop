import Testing
@testable import LoopCore

@Suite struct HealthActivityIdTests {
    @Test func marksOnlyTheIdsMadeForAppleHealth() {
        #expect(HealthActivityId.isHealth(HealthActivityId.make(0)))
        #expect(HealthActivityId.isHealth(HealthActivityId.make(.max)))
        #expect(!HealthActivityId.isHealth(StravaActivityId.make(1_000)))
        #expect(!HealthActivityId.isHealth(20_000_000_000))
    }
}
