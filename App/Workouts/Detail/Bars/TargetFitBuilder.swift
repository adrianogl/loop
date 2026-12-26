import FITReader
import WorkoutAnalysis

enum TargetFitBuilder {
    private typealias C = WorkoutBarConstants

    static func fit(_ block: WorkoutBlock) -> TargetFit {
        guard block.status != .notExecuted, let target = block.prescribed?.target else { return .none }
        switch target {
        case .open: return .none
        case let .speed(low, high): return fit(block, low: low, high: high)
        case .heartRateBpm, .heartRatePercentMax, .heartRateZone:
            return switch block.status {
            case .inTarget: .onTarget
            case .aboveTarget: .above
            case .belowTarget: .below
            default: .none
            }
        }
    }

    static func isOnTarget(_ block: WorkoutBlock) -> Bool {
        meetsTarget(block) || (block.status == .slower && fit(block) == .onTarget)
    }

    static func excess(_ block: WorkoutBlock) -> Int {
        guard case let .speed(low, high)? = block.prescribed?.target, let speed = block.avgSpeed, speed > 0 else { return 0 }
        let pace = FeedbackSession.displayedPace(speed)
        if high > 0, pace < FeedbackSession.displayedPace(high) { return pace - FeedbackSession.displayedPace(high) }
        if low > 0, pace > FeedbackSession.displayedPace(low) { return pace - FeedbackSession.displayedPace(low) }
        return 0
    }

    static func isHeartRate(_ target: StepTarget?) -> Bool {
        switch target {
        case .heartRateBpm, .heartRatePercentMax, .heartRateZone: true
        case .speed, .open, nil: false
        }
    }

    private static func fit(_ block: WorkoutBlock, low: Double, high: Double) -> TargetFit {
        guard let speed = block.avgSpeed, speed > 0, low > 0 || high > 0 else { return .none }
        let excess = excess(block)
        guard excess < 0 else { return excess > C.roundingSeconds ? .below : .onTarget }
        var faster = block
        faster.status = .faster
        return isFasterWithinTolerance(faster) ? .onTarget : .above
    }
}
