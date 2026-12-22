import Metrics
import Testing

@Suite struct GoalProximityTests {
    @Test func isFullAtTheGoalAndEmptyFivePercentAbove() {
        #expect(goalProximity(today: 2_400, target: 2_400) == 1)
        #expect(goalProximity(today: 2_300, target: 2_400) == 1)
        #expect(goalProximity(today: 2_520, target: 2_400) == 0)
        #expect(goalProximity(today: 3_000, target: 2_400) == 0)
        #expect(abs(goalProximity(today: 2_460, target: 2_400) - 0.5) < 1e-9)
    }

    @Test func isEmptyWithoutPredictionOrGoal() {
        #expect(goalProximity(today: 0, target: 2_400) == 0)
        #expect(goalProximity(today: 2_400, target: 0) == 0)
    }
}
