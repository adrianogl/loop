import CoreGraphics

enum TrainerDayScreenConstants {
    static let segmentHeight: CGFloat = 36
    static let segmentSpacing: CGFloat = 4
    static let trackPadding: CGFloat = 3
    static let segmentRadius: CGFloat = 10
    static let trackRadius = segmentRadius + trackPadding
    static let runChipSpacing: CGFloat = 6
    static let distanceSize: CGFloat = 44
    static let timeSize: CGFloat = 20
    static let scale = 0.7
    static let runItems = 2
    static let period = "."
    static let warningMark = "! "
    static let difficultyFormat = "%@, carga %d de 10."
    static let weekFormat = "semana %d"
    static let strengthPrefix = "Força · "
}
