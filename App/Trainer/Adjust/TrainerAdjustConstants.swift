import CoreGraphics
import Foundation
import Insights

enum TrainerAdjustConstants {
    static let groups: [TrainerAdjustGroup: [TrainerAdjustChip]] = [
        .days: [.postponeWorkout, .swapDay, .postponeLong, .reorderWeek],
        .load: [.pain, .littleTime, .lighterWeek],
        .plan: [.paces, .goal],
    ]
    static let categoryHints: [TrainerAdjustChip: TrainerRequestCategory] = [.pain: .pain, .lighterWeek: .fatigue, .goal: .goalChanged]
    static let excludedCategories: [TrainerAdjustChip: Set<TrainerRequestCategory>] = [.littleTime: [.moreTime]]
    static let dayWindow = 14
    static let weekendIndex = 5
    static let daysPerWeek = 7
    static let rowLimit = 8
    static let fieldHeight: CGFloat = 46
    static let askSymbol = "bubble.left"
    static let unavailableDayOpacity = 0.45
    static let resultAnchor = "result"
    static let buttonSymbol = "slider.horizontal.3"
    static let selectedMark = "✓"
    static let detailSeparator = " · "
    static let expandedBar: CGFloat = 2
    static let laneMinHeight: CGFloat = 44
    static let rulerColumns = 7
    static let rulerCellHeight: CGFloat = 52
    static let rulerSelectedBorder: CGFloat = 1.5
}
