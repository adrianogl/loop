import CoreGraphics

enum TrainerWeekBoardConstants {
    static let spacing: CGFloat = 10
    static let dayWidth: CGFloat = 32
    static let statusWidth: CGFloat = 16
    static let rowHeight: CGFloat = 44
    static let typeDot: CGFloat = 6
    static let typeDotSpacing: CGFloat = 3
    static let volumeSize: CGFloat = 17
    static let space = " "
    static let separator = " · "
    static let strengthJoiner = " + "
    static let attention = "! "
    static let kilometerSuffix = " km"
    static let loadFormat = "Carga %d de 10"
    static let loadPlannedFormat = "Carga %d de 10 · previsto %d"
    static let volumeFormat = "%@ de %@ km"
    static let movedFormat = "%@ de %@ foi para %@"
}
