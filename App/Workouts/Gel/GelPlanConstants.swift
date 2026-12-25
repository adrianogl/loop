import CoreGraphics

enum GelViewConstants {
    static let circleSize: CGFloat = 22
    static let circleLine: CGFloat = 1.5
    static let routeHeight: CGFloat = 44
    static let routeLineHeight: CGFloat = 4
    static let routeBlockHeight: CGFloat = 8
    static let routeCircleSize: CGFloat = 22
    static let routeCircleLine: CGFloat = 2
    static let routeLabelWidth: CGFloat = 44
    static let rowSpacing: CGFloat = 8
}

enum GelPlanTextConstants {
    static let singular = "Leve 1 gel"
    static let pluralFormat = "Leve %d géis"
    static let kilometerFormat = "km %@"
    static let pauseFormat = "Pausa do km %@"
    static let laneKilometerFormat = "Km %@"
    static let minutesFormat = "~%d min"
    static let separator = " · "
    static let pauseNote = "Nas pausas paradas, com água."
    static let waterNote = "Com água."
    static let sectionFormat = "Gel · %d no total"
    static let ruleWithPauses = "Um gel a cada 40 min, puxado para a pausa anterior. Sem gel nos últimos 15 min."
    static let ruleContinuous = "Um gel a cada 40 min. Sem gel nos últimos 15 min."
    static let fadeFormat = "! No longão de %@ o pace caiu a partir do km %d. %@ vem %d km antes."
    static let ordinals = ["O primeiro gel", "O segundo gel", "O terceiro gel", "O quarto gel", "O quinto gel"]
    static let onlyGel = "O gel"
    static let numberedFormat = "O gel %d"
    static let dateFormat = "%02d/%02d"
    static let start = "0"
    static let accessibilityFormat = "%@, %@"
}
