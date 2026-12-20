import CoreGraphics
import Insights

enum TrainerDifficultyConstants {
    static let segments = 10
    static let segmentHeight: CGFloat = 8
    static let segmentSpacing: CGFloat = 3
    static let rowLabelWidth: CGFloat = 58
    static let plannedOpacity = 0.35
    static let blockScoreSize: CGFloat = 24
    static let weekChartHeight: CGFloat = 110
    static let weekBarSpacing: CGFloat = 8
    static let weekBarRadius: CGFloat = 6
    static let restBarHeight: CGFloat = 6
    static let restBarRadius: CGFloat = 3
    static let minimumBarHeight: CGFloat = 10
    static let dashedLineWidth: CGFloat = 2
    static let dashPattern: [CGFloat] = [4, 3]
    static let todayLineWidth: CGFloat = 2
    static let todayRingGap: CGFloat = 2
    static let labelHeight: CGFloat = 14
    static let maxScore = 10.0
    static let pillDot: CGFloat = 10
    static let pillSwatchRadius: CGFloat = 2
    static let minimumZoneMinutes = 1
    static let percent = 100.0

    static let sectionTitle = "Dificuldade"
    static let intensityLabel = "Intensidade"
    static let loadLabel = "Carga"
    static let plannedLoadLabel = "Prevista"
    static let doneLoadLabel = "Feita"
    static let outOf = "/10"
    static let weekOutOfFormat = "de %d"
    static let separator = " · "
    static let noHeartRate = "sem FC"
    static let plannedIntensityFormat = "previsto %@"
    static let plannedLoadFormat = "prevista %d"
    static let weekPlannedFormat = "previsto %d"
    static let lightLongestFormat = "Quase tudo em Z%d, mas são %@: o treino mais longo da semana."
    static let lightFormat = "Quase tudo em Z%d: %@."
    static let aboveFormat = "%d min em Z%d ou acima, %d%% do tempo."
    static let referencesFormat = "%@ tem carga %d; %@, %d."
    static let referenceFormat = "%@ tem carga %d."
    static let workoutNameFormat = "%@ de %@ km"
    static let reasonFormat = "%@: %d min em Z%d contra %d previstos."
    static let reasonNoneFormat = "%@: %d min em Z%d, nenhum previsto."
    static let harderThanPlanned = "Mais forte que o previsto"
    static let lighterThanPlanned = "Mais leve que o previsto"
    static let heavierThanPlanned = "Custou mais que o previsto"
    static let easierThanPlanned = "Custou menos que o previsto"
    static let heatFormat = "Calor de %d °C, dia abafado."
    static let averageSame = "Carga igual à média das últimas 8 semanas."
    static let averageAboveFormat = "Carga acima da média das últimas 8 semanas (%d)."
    static let averageBelowFormat = "Carga abaixo da média das últimas 8 semanas (%d)."
    static let dayWord = "dia"
    static let daysWord = "dias"
    static let longFormat = "o longão %@ de %@"
    static let countWords = ["um", "dois", "três", "quatro", "cinco", "seis", "sete"]
    static let listSeparator = ", "
    static let listLast = " e "

    static let intensityNames: [TrainerIntensity: String] = [.light: "leve", .moderate: "moderado", .hard: "forte"]
    static let intensityLetters: [TrainerIntensity: String] = [.light: "L", .moderate: "M", .hard: "F"]
    static let intensityPlurals: [TrainerIntensity: String] = [.light: "leves", .moderate: "moderados", .hard: "fortes"]
    static let intensityOrder: [TrainerIntensity] = [.hard, .moderate, .light]
    static let namedIntensities: Set<TrainerIntensity> = [.hard, .moderate]
    static let shortNames: [TrainerDayKind: String] = [
        .easy: "rodagem", .threshold: "limiar", .vo2max: "VO2", .optionalEasy: "opcional", .long: "longão", .race: "prova", .off: "folga",
    ]
    static let indefiniteNames: [TrainerDayKind: String] = [
        .easy: "uma rodagem", .threshold: "um limiar", .vo2max: "um VO2", .optionalEasy: "uma opcional", .long: "um longão", .race: "uma prova", .off: "uma folga",
    ]
}
