import CoreGraphics

enum TrainerWeekBoardConstants {
    static let spacing: CGFloat = 10
    static let dayWidth: CGFloat = 32
    static let distanceWidth: CGFloat = 86
    static let markWidth: CGFloat = 18
    static let rowHeight: CGFloat = 44
    static let todayOutset: CGFloat = 8
    static let space = " "
    static let strengthJoiner = " + "
    static let minuteUnit = "min"
    static let heartRateFormat = "FC %d"
    static let strengthLabel = "Força"
    static let doneLabel = "feito"
    static let labelSeparator = ", "
    static let loadWidth: CGFloat = 240
    static let captionSeparator = " · "
    static let plannedLoadLabel = "prevista "
    static let doneLoadLabel = "feita "
    static let loadLabel = "carga "
    static let loadScale = "/10"
    static let loadHeight: CGFloat = 8
    static let loadEmptyOpacity = 0.16
    static let loadPlannedOpacity = 0.45
    static let loadSegmentSpacing: CGFloat = 3
    static let loadBarSpacing: CGFloat = 3
    static let loadSpacing: CGFloat = 6
    static let scoreFormat = "nota %d"
    static let plannedDistanceFormat = "de %@"
    static let restRowHeight: CGFloat = 36
    static let unitSpacing: CGFloat = 3
    static let kilometerUnit = "km"
    static let movedFormat = "%@ de %@ foi para %@"
    static let movedPluralFormat = "%@ de %@ foram para %@"
}
