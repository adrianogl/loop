import CoreGraphics
import Insights

enum TrainerDifficultyConstants {
    static let segments = 10
    static let segmentHeight: CGFloat = 8
    static let segmentSpacing: CGFloat = 3
    static let rowLabelWidth: CGFloat = 58
    static let plannedOpacity = 0.55
    static let blockScoreSize: CGFloat = 24
    static let weekScoreSize: CGFloat = 30
    static let weekChartHeight: CGFloat = 92
    static let weekBarSpacing: CGFloat = 8
    static let weekBarRadius: CGFloat = 6
    static let restBarHeight: CGFloat = 6
    static let restBarRadius: CGFloat = 3
    static let minimumBarHeight: CGFloat = 10
    static let dashedLineWidth: CGFloat = 1.5
    static let dashPattern: [CGFloat] = [4, 3]
    static let dashedOpacity = 0.7
    static let todayLineWidth: CGFloat = 2
    static let labelHeight: CGFloat = 14
    static let maxScore = 10.0
    static let minimumZoneMinutes = 1

    static let label = "Dificuldade"
    static let doneLabel = "Custou"
    static let plannedLabel = "Previsto"
    static let sectionTitle = "Dificuldade"
    static let outOf = "/10"
    static let separator = " · "
    static let noHeartRate = "sem FC"
    static let plannedSuffix = "previsto"
    static let weekPlannedSuffix = "prevista"
    static let upcomingLegend = "ainda vem"
    static let historyShort = "A nota aparece depois de 10 corridas com FC."
    static let zoneMinutesFormat = "%d min em Z%d"
    static let heavierFormat = "Mais pesado que %@ (%d/10)"
    static let lighterFormat = "mais leve que %@ (%d/10)"
    static let lighterOpeningFormat = "Mais leve que %@ (%d/10)"
    static let workoutNameFormat = "%@ de %@ km"
    static let reasonUpFormat = "A FC subiu para Z%d: %d min em Z%d contra %d previstos."
    static let reasonDownFormat = "A FC ficou abaixo do previsto: %d min em Z%d contra %d previstos."
    static let heatFormat = "Calor de %d °C, dia abafado."
    static let averageHeavierFormat = "Mais pesada que a sua média das últimas 8 semanas (%d/10)."
    static let averageLighterFormat = "Mais leve que a sua média das últimas 8 semanas (%d/10)."
    static let averageSameFormat = "No nível da sua média das últimas 8 semanas (%d/10)."
    static let strongOneFormat = "Um dia forte: %@."
    static let strongManyFormat = "%@ dias fortes: %@."
    static let heavierOneFormat = "%@ custou mais que o previsto."
    static let heavierManyFormat = "%@ custaram mais que o previsto."
    static let countWords = ["Um", "Dois", "Três", "Quatro", "Cinco", "Seis", "Sete"]
    static let listSeparator = ", "
    static let listLast = " e "

    static let bandNames: [TrainerDifficultyBand: String] = [.light: "leve", .moderate: "moderado", .hard: "forte", .veryHard: "muito forte"]
    static let shortNames: [TrainerDayKind: String] = [
        .easy: "rodagem", .threshold: "limiar", .vo2max: "VO2", .optionalEasy: "opcional", .long: "longão", .race: "prova", .off: "folga",
    ]
    static let articleNames: [TrainerDayKind: String] = [
        .easy: "a rodagem", .threshold: "o limiar", .vo2max: "o VO2", .optionalEasy: "a opcional", .long: "o longão", .race: "a prova", .off: "a folga",
    ]
}
