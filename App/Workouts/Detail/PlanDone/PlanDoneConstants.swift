import SwiftUI

enum PlanDoneConstants {
    static let title = "Previsto e realizado"
    static let planned = "previsto"
    static let done = "realizado"
    static let missing = "–"
    static let missingSpoken = "sem previsão"

    static let time = "Tempo"
    static let timeWithRests = "Tempo com os descansos"
    static let heartRate = "FC média"
    static let heartRateRepeats = "FC média dos tiros"
    static let heartRateBlock = "FC média do bloco"
    static let progression = "Do primeiro ao último tiro"
    static let ending = "Ritmo no fim"
    static let endingLastBlock = "Ritmo no fim do último bloco"
    static let aerobic = "Efeito aeróbico"
    static let anaerobic = "Efeito anaeróbico"
    static let load = "Carga do relógio"
    static let goalFormat = "Diferença para a meta de %@ km"
    static let highZones = "Tempo em Z4–Z5"

    static let inside = "dentro"
    static let equal = "igual"
    static let equalAtEnd = "igual no fim"
    static let droppedAtEnd = "caiu no fim"
    static let aboveFormat = "%@ acima"
    static let belowFormat = "%@ abaixo"
    static let fasterFormat = "%d s mais rápido"
    static let slowerFormat = "%d s mais lento"

    static let secondsFormat = "%d s"
    static let minutesFormat = "%d min"
    static let gapFormat = "%d s/km"
    static let fasterGapFormat = "−%d s/km"
    static let rangeSeparator = "–"
    static let progressionSeparator = " → "
    static let secondsPerMinute = 60.0
    static let effectScale = 10.0
    static let metersTolerance = 1.0

    static let spokenSeparator = ", "
    static let spokenReplacements = [("≈ ", "cerca de "), ("–", " a "), (" → ", " até "), ("−", "menos "), ("+", "mais "), ("s/km", "segundos por km")]

    static let stackedTypeSize = DynamicTypeSize.xxLarge
    static let rowPadding: CGFloat = 10
}
