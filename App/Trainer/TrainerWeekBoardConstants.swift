import CoreGraphics

enum TrainerWeekBoardConstants {
    static let spacing: CGFloat = 10
    static let dayWidth: CGFloat = 32
    static let statusWidth: CGFloat = 28
    static let rowHeight: CGFloat = 44
    static let volumeSize: CGFloat = 17
    static let space = " "
    static let strengthJoiner = " + "
    static let attention = "! "
    static let loadWidth: CGFloat = 110
    static let comparedLoadWidth: CGFloat = 90
    static let loadLabelSpacing: CGFloat = 8
    static let plannedLoadFormat = "prevista %d"
    static let doneLoadFormat = "feita %d"
    static let loadHeight: CGFloat = 4
    static let loadSegmentSpacing: CGFloat = 2
    static let loadSpacing: CGFloat = 6
    static let unitSpacing: CGFloat = 3
    static let workoutLoadFormat = "carga %d de 10"
    static let kilometerUnit = "km"
    static let kilometerSuffix = " km"
    static let loadFormat = "Carga da semana %d/10"
    static let loadPlannedFormat = "Carga da semana %d/10 · previsto %d"
    static let volumeFormat = "%@ de %@ km"
    static let movedFormat = "%@ de %@ foi para %@"
}
