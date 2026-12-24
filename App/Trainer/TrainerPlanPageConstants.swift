import CoreGraphics

enum TrainerPlanPageConstants {
    static let linkHeight: CGFloat = 44
    static let warningMark = "! "
    static let period = "."
    static let space = " "
    static let noBreakSpace = "\u{00A0}"
    static let separator = " · "
    static let weekFormat = "Semana %d."
    static let weekFallback = "Semana."
    static let entryDays = "Dias de entrada."
    static let weekProgressFormat = "%d de %d"
    static let oneWeekLeft = "falta 1 semana"
    static let weeksLeftFormat = "faltam %d semanas"
    static let thresholdLineFormat = "Limiar %@ · a meta pede ~%@"
    static let thresholdGapFormat = "! %d s"
    static let versionFormat = "v%d · %@"
    static let endedFormat = "Ciclo encerrado · %d semanas"
    static let captionJoiner = ", "
    static let strengthSessionsFormat = "Força · %d sessões"
    static let strengthPrefix = "Força · "
    static let weekOfPrefix = "Semana de "
}
