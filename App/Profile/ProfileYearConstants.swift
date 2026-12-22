import CoreGraphics

enum ProfileYearConstants {
    static let fileName = "strength-set-counts.json"
    static let batchSize = 3
    static let batchPause: Duration = .milliseconds(400)
    static let missingStatus = 404
    static let secondsPerHour = 3_600.0
    static let columnCount = 3
    static let titleWidth: CGFloat = 78
    static let numberSize: CGFloat = 28
    static let numberScale = 0.6
    static let rowPadding: CGFloat = 12
    static let pending = "…"
    static let run = "Corrida"
    static let strength = "Força"
    static let kilometers = "km"
    static let countingSets = "contando séries"
    static let spokenSeparator = ", "
}
