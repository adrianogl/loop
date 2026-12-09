import CoreGraphics
import Foundation
import Insights

enum TrainerReorderConstants {
    static let workoutPrefix = "w"
    static let strengthPrefix = "s"
    static let payloadSeparator: Character = ":"
    static let dayColumnWidth: CGFloat = 44
    static let kindBarWidth: CGFloat = 6
    static let kindBarHeight: CGFloat = 28
    static let trayDash: [CGFloat] = [6, 4]
    static let trayLineWidth: CGFloat = 1.5
    static let dropHighlightWidth: CGFloat = 1.5
    static let pastOpacity = 0.5
    static let gripSymbol = "line.3.horizontal"
    static let doneSymbol = "checkmark"
    static let changedTag = "mudou"
    static let warningSymbol = "exclamationmark.triangle"
    static let traySymbol = "tray"
    static let watchSymbol = "applewatch"
    static let infoSymbol = "info.circle"
    static let arrow = "→"
    static let warningOpacity = 0.10
    static let hardKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long, .race]
}
