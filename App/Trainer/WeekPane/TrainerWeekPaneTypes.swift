import LoopCore
import SwiftUI

struct TrainerWeekPaneRow: Identifiable {
    let id: String
    let route: TrainerRoute
    let lane: TrainerWeekLaneData
    let isSelected: Bool
}

struct TrainerRouteOpener {
    let open: (TrainerRoute) -> Void
}

struct TrainerPlanChoice: Equatable {
    let route: TrainerRoute
    let day: Day
}
