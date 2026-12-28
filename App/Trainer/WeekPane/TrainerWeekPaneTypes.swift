import LoopCore
import SwiftUI

struct TrainerWeekPaneRow: Identifiable {
    let id: String
    let route: TrainerRoute
    var content: TrainerWeekLaneContent
    let isSelected: Bool?

    var isHighlighted: Bool {
        if let isSelected { return isSelected }
        guard case .workout(let lane) = content else { return false }
        return lane.isToday
    }
}

struct TrainerRouteOpener {
    let open: (TrainerRoute) -> Void
}

struct TrainerPlanChoice: Equatable {
    let route: TrainerRoute
    let day: Day
}
