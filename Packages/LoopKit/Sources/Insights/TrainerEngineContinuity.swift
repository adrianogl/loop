import Foundation
import LoopCore

extension TrainerEngine {
    static func continuing(_ reached: TrainerSkeletonState, startMeters: Double?, context: TrainerSkeletonContext) -> TrainerSkeletonState {
        var state = reached
        if let startMeters {
            state.volume = startMeters
            state.returning = true
        }
        state.volume = min(state.volume, context.peakVolume)
        if state.volume != reached.volume { state.long = min(state.long, context.longCap(at: state.volume)) }
        return state
    }
}
