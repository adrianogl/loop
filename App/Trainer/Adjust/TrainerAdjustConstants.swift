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
    static let questionMark: Character = "?"
    static let dayColumnWidth: CGFloat = 52
    static let sendSize: CGFloat = 46
    static let fieldHeight: CGFloat = 46
    static let proposalBorderOpacity = 0.35
    static let sendSymbol = "arrow.up"
    static let buttonSymbol = "slider.horizontal.3"
    static let selectedSymbol = "checkmark.circle.fill"
    static let unselectedSymbol = "circle"
    static let changeSymbol = "arrow.right"
    static let keptCellOpacity = 0.6
    static let choiceFillOpacity = 0.14
    static let choiceBorderOpacity = 0.5
    static let choiceIconSpacing: CGFloat = 4
    static let dayCellWidth: CGFloat = 108
    static let dayCellHeight: CGFloat = 66
    static let groupMinWidth: CGFloat = 200
    static let unavailableDayOpacity = 0.45
    static let resultAnchor = "result"
}
