import Foundation
import Insights

enum TrainerPlanScreenConstants {
    static let cardSpacing: CGFloat = 4
    static let rowMinHeight: CGFloat = 44
    static let rowsTop: CGFloat = 6
    static let runningKinds: Set<TrainerDayKind> = [.easy, .threshold, .vo2max, .optionalEasy, .long]
    static let builders: [StrengthPlanBuilder] = [.trainer, .claude]
    static let rowLogoSize: CGFloat = 22
    static let menuSymbol = "ellipsis.circle"
    static let weekdayInitials = ["S", "T", "Q", "Q", "S", "S", "D"]
    static let dayCircle: CGFloat = 34
    static let daySpacing: CGFloat = 6
    static let offDash: [CGFloat] = [3, 3]
    static let offLineWidth: CGFloat = 1.5
}
