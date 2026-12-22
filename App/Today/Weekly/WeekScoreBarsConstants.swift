import CoreGraphics

enum WeekScoreBarsConstants {
    static let aboveMark = "↗\u{FE0E}"
    static let spacing: CGFloat = 6
    static let markSpacing: CGFloat = 2
    static let width: CGFloat = 14
    static let height: CGFloat = 30
    static let radius: CGFloat = 3
    static let minimumShare = 0.08
    static let fullScore = 100.0
    static let titleFormat = "Últimas %d semanas"
    static let legend = "↗\u{FE0E} acima do esperado"
    static let accessibilityItemFormat = "%d"
    static let accessibilityAboveFormat = "%d, acima do esperado"
    static let accessibilityJoin = ", "
}
