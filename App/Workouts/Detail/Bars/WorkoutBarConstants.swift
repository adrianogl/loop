import SwiftUI

enum WorkoutBarConstants {
    static let roundingSeconds = 1
    static let barsPerBlock = 1_000
    static let fullKilometerShare = 0.9
    static let shortestMeters = 100.0
    static let shortestWeight = 0.8
    static let largestWeight = 4.5
    static let pauseWeight = 0.5
    static let pauseShare = 0.07

    static let onTargetOpacity = 0.62
    static let pauseOpacity = 0.22
    static let unselectedOpacity = 0.35
    static let borderWidth: CGFloat = 1.5
    static let borderDash: [CGFloat] = [4, 3]
    static let barRadius: CGFloat = 4
    static let barSpacing: CGFloat = 2
    static let denseSpacing: CGFloat = 1
    static let denseBars = 45
    static let groupSpacing: CGFloat = 12
    static let minimumGroupWidth: CGFloat = 38
    static let compactHeight: CGFloat = 130
    static let regularHeight: CGFloat = 150
    static let minimumTextScale = 0.6
    static let largestChartText = DynamicTypeSize.xLarge
    static let legendSwatch: CGFloat = 9
    static let legendRadius: CGFloat = 2.5

    static let tileColumns = 6
    static let largeTextTileColumns = 3
    static let tileSpacing: CGFloat = 6
    static let tileValueSize: CGFloat = 17
    static let sectionValueSize: CGFloat = 20

    static let chartTitle = "Ritmo e FC"
    static let paceOption = "Ritmo"
    static let heartRateOption = "FC"
    static let toggleWidth: CGFloat = 170
    static let bar = "trecho"
    static let kilometer = "km"
    static let barHintFormat = "Toque num %@ para ver o ritmo, o alvo e a FC."
    static let barHintWithoutTargetFormat = "Toque num %@ para ver o ritmo e a FC."
    static let sectionHintFormat = "Toque num %@ para ver o detalhe dele."

    static let legendOnTarget = "no alvo"
    static let legendFaster = "mais rápido"
    static let legendSlower = "mais lento"
    static let legendHeartRateAbove = "FC acima do alvo"
    static let legendHeartRateBelow = "FC abaixo do alvo"
    static let legendPause = "pausa ou trote"

    static let onTargetFormat = "no alvo de %@"
    static let onTargetFasterFormat = "no alvo de %@ (%d s mais rápido)"
    static let onTargetSlowerFormat = "no alvo de %@ (%d s mais lento)"
    static let fasterFormat = "%d s mais rápido que o alvo de %@"
    static let slowerFormat = "%d s mais lento que o alvo de %@"
    static let heartRateAboveFormat = "FC acima do alvo de %@"
    static let heartRateBelowFormat = "FC abaixo do alvo de %@"
    static let targetFormat = "alvo de %@"
    static let heartRateFormat = "FC %d"
    static let notDone = "não feito"
    static let incomplete = "incompleto"
    static let separator = ", "
    static let nameSeparator = ": "

    static let pause = "Pausa"
    static let jog = "Trote"
    static let warmup = "Aquecimento"
    static let warmupShort = "Aquece"
    static let cooldown = "Desaquecimento"
    static let cooldownShort = "Desaquece"
    static let strides = "Strides"
    static let stridesFormat = "Strides %@"
    static let run = "Corrida"
    static let block = "Bloco"
    static let kilometerFormat = "Km %d"
    static let kilometerShortFormat = "km %d"
    static let partKilometerFormat = "%@, km %d"
    static let ordinalFormat = "%dº"
    static let repeatFormat = "%dº tiro"
    static let repeatSizedFormat = "%dº tiro de %@"
    static let blockFormat = "%dº bloco"
    static let blockSizedFormat = "%dº bloco de %@"
    static let strideFormat = "%dº stride"
    static let seriesFormat = "%d × %@"
    static let titleFormat = "%@, %@"
    static let meterUnit = " m"

    static let targetDetailFormat = "alvo %@"
    static let pauseDetailFormat = "pausa %@"
    static let jogDetailFormat = "trote %@"
    static let detailSeparator = " · "
    static let average = "média"
}
