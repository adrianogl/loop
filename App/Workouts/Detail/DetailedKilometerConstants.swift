import CoreGraphics

enum DetailedKilometerConstants {
    static let minimumShare = 0.5
    static let paceRange = 20.0
    static let heartRateRange = 15.0
    static let labelWidth: CGFloat = 48
    static let valueWidth: CGFloat = 42
    static let barHeight: CGFloat = 16
    static let barRadius: CGFloat = 4
    static let averageOverflow: CGFloat = 3
    static let averageWidth: CGFloat = 1.5
    static let rowSpacing: CGFloat = 5
    static let noteSpacing: CGFloat = 1
    static let valueSize: CGFloat = 19
    static let kilometerFormat = "km %d"
    static let lastMetersFormat = "últimos %@"
    static let heartRateFormat = "FC %d"
    static let beatsFormat = "%d bpm"
    static let maxHeartRateFormat = "até %d"
    static let climbFormat = "subida de %d m, igual a %@ no plano"
    static let pauseFormat = "pausa de %@"
    static let pausesFormat = "pausas de %@"
    static let noteSeparator = " · "
    static let spokenSeparator = ", "
    static let strideFormat = "%d stride"
    static let stridesFormat = "%d strides"
    static let sizedStrideFormat = "%d stride de %@"
    static let sizedStridesFormat = "%d strides de %@"
    static let averageFormat = "Tracejado: média %@ %@, %@."
    static let paceDirection = "Barra mais longa é mais rápida."
    static let heartRateDirection = "Barra mais longa é FC maior."
}
