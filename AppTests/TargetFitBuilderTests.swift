import FITReader
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct TargetFitBuilderTests {
    private static func block(pace: Double, status: BlockStatus, target: StepTarget? = SyntheticRun.pace(240, 246)) -> WorkoutBlock {
        let step = SyntheticRun.step(0, .active, meters: 1_000, target: target ?? .open)
        return WorkoutBlock(
            kind: .active, ordinal: 1, label: "Bloco 1", prescribed: target == nil ? nil : step, laps: [], seconds: pace, distance: 1_000, avgSpeed: 1_000 / pace,
            avgHeartRate: 150, maxHeartRate: nil, dominantZone: 3, status: status
        )
    }

    @Test(arguments: [
        (243.0, BlockStatus.inTarget, TargetFit.onTarget), (247, .slower, .onTarget), (248, .slower, .below), (260, .slower, .below),
        (236, .faster, .onTarget), (225, .faster, .above),
    ])
    func paceIsClassifiedWithTheTolerance(pace: Double, status: BlockStatus, fit: TargetFit) {
        let block = Self.block(pace: pace, status: status)
        #expect(TargetFitBuilder.fit(block) == fit)
        #expect(TargetFitBuilder.isOnTarget(block) == (fit == .onTarget))
    }

    @Test func excessIsInWholeSeconds() {
        #expect(TargetFitBuilder.excess(Self.block(pace: 250, status: .slower)) == 4)
        #expect(TargetFitBuilder.excess(Self.block(pace: 230, status: .faster)) == -10)
        #expect(TargetFitBuilder.excess(Self.block(pace: 243, status: .inTarget)) == 0)
    }

    @Test func heartRateTargetFollowsTheStatus() {
        let target = StepTarget.heartRateZone(2)
        #expect(TargetFitBuilder.fit(Self.block(pace: 300, status: .inTarget, target: target)) == .onTarget)
        #expect(TargetFitBuilder.fit(Self.block(pace: 300, status: .aboveTarget, target: target)) == .above)
        #expect(TargetFitBuilder.fit(Self.block(pace: 300, status: .belowTarget, target: target)) == .below)
    }

    @Test func missingTargetAndMissingBlockHaveNoFit() {
        #expect(TargetFitBuilder.fit(Self.block(pace: 300, status: .noTarget, target: nil)) == .none)
        #expect(TargetFitBuilder.fit(Self.block(pace: 300, status: .notExecuted)) == .none)
    }
}
