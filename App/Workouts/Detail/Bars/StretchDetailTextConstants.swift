import SwiftUI

enum StretchDetailTextConstants {
    static let onTarget = "No alvo."
    static let fasterFormat = "%d s mais rápido que o alvo%@."
    static let slowerFormat = "%d s mais lento que o alvo%@."
    static let climbFormat = ", com %d m de subida"
    static let descentFormat = ", com %d m de descida"
    static let flatPaceFormat = "No plano, equivale a %@."
    static let windFormat = "Vento %@ de %@; %@ %@."
    static let fastestFormat = "Foi o %@ mais rápido dos %d."
    static let slowestFormat = "Foi o %@ mais lento dos %d."
    static let fasterThanAverageFormat = "%d s mais rápido que a média."
    static let slowerThanAverageFormat = "%d s mais lento que a média."
    static let sameAsAverage = "Igual à média."
    static let incompleteFormat = "Incompleto, %@."
    static let minimumRanked = 3

    static let paceCurveFormat = "ritmo no %@"
    static let heartRateCurveFormat = "FC no %@"
    static let curveRangeFormat = "%@ → %@"

    static let heartRate = "FC média"
    static let heartRateZoneFormat = "FC média, %@"
    static let maxHeartRate = "FC máxima"
    static let elevation = "desnível"
    static let elevationFormat = "+%d −%d m"
    static let cadence = "cadência"
    static let stride = "passada"
    static let strideFormat = "%@ m"
    static let stance = "contato com o solo"
    static let stanceFormat = "%d ms"
    static let runningFormCaptions: Set<String> = [cadence, stride, stance]
    static let pauseFormat = "na pausa de %@"
    static let pauseAfter = "pausa depois"
    static let dropFormat = "−%d bpm"
    static let riseFormat = "+%d bpm"
    static let sameHeartRate = "0 bpm"
    static let pauseRangeFormat = "de %d para %d"
    static let averageFormat = "média %@"
    static let equalToAverage = "igual à média"
    static let aboveAverageFormat = "%d acima da média"
    static let belowAverageFormat = "%d abaixo da média"

    static let columns = 3
    static let largeTextColumns = 2
    static let columnSpacing: CGFloat = 14
    static let rowSpacing: CGFloat = 12
    static let curveSpacing: CGFloat = 20
    static let minimumPaceSpan = 20.0
    static let minimumHeartRateSpan = 10.0
    static let curveHeight: CGFloat = 44
    static let curveInset: CGFloat = 4
    static let curveLineWidth: CGFloat = 2
    static let bandOpacity = 0.3
    static let valueSize: CGFloat = 20
}
