import Foundation
import Insights
import LoopCore

struct TrainerZoneTrendKey: Equatable {
    let day: Day
    let runCount: Int
    let lastRunId: Int64?
    let target: TrainerTarget?
    let overrides: [TrainerPaceKind: Double]
}
