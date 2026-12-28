import CoreGraphics

enum LastRunConstants {
    static let windowDays = 60.0
    static let maxSimilar = 3
    static let secondsPerDay = 86_400.0
    static let heartRateHighDelta = 8.0
    static let paceSameSeconds = 5.0
    static let heartRateSameDelta = 3.0
    static let readinessLow = 50
    static let climbShown = 150.0
    static let minutesPerHour = 60
    static let chartHeight: Double = 64
    static let chartPaddingRatio = 0.05
    static let zonesHeight: Double = 6
    static let secondsPerMinute = 60.0
    static let dateFormat = "EEE dd/MM"
    static let shortDateFormat = "dd/MM"

    static let compactTitleFormat = "%@ %@ km"
    static let compactHeartRateFormat = "FC %d"
    static let compactPlanFormat = "%d%% do plano"
    static let compactScoreSize: Double = 34
    static let relativeToday = "hoje"
    static let relativeYesterday = "ontem"
    static let distanceTitle = "Distância"
    static let paceTitle = "Pace"
    static let blocksPaceTitle = "Pace dos blocos"
    static let heartRateTitle = "FC média"
    static let blocksHeartRateTitle = "FC dos blocos"
    static let climbTitle = "Subida"
    static let kmValueFormat = "%@ km"
    static let climbValueFormat = "+%d m"
    static let attentionPrefix = "! "
    static let openWorkout = "Ver treino"
    static let chartLegendLine = "— pace por km   - - FC"
    static let heartRateDash: [CGFloat] = [4, 3]
    static let compactDateSeparator = " · "
    static let minutesFormat = "%d min"
    static let hoursMinutesFormat = "%dh%02d"
    static let planFormat = "plano %@ km"
    static let percentFormat = "%d%%"
    static let paceLabel = "pace /km"
    static let climbLabel = "subida"
    static let climbFormat = "%d m"
    static let chartLegendPace = "pace por km"
    static let chartLegendHeartRate = "FC"
    static let fadeFormat = "queda no km %d"
    static let chartTitle = "Pace e FC por km"
    static let noSimilarFormat = "Sem outros treinos de %@ nos últimos 60 dias."
    static let noSimilarNamed = "Sem outros treinos parecidos nos últimos 60 dias."
    static let similarTitle = "Treinos parecidos"
    static let rowFormat = "%@ km"
    static let rowClimbFormat = "%@ km · +%d m"

    static let kindTitles: [SessionKind: String] = [.long: "Longão", .threshold: "Limiar", .intervals: "VO2 máx", .easy: "Rodagem", .race: "Prova"]
    static let recentTitles: [SessionKind: String] = [
        .long: "Longões recentes", .threshold: "Limiares recentes", .intervals: "VO2 máx recentes", .easy: "Rodagens recentes", .race: "Provas recentes",
    ]
    static let kindNames: [SessionKind: String] = [.long: "longão", .threshold: "limiar", .intervals: "VO2 máx", .easy: "rodagem", .race: "prova"]

    static let feminineKinds: Set<SessionKind> = [.easy, .race]
    static let articles = (feminine: "a", masculine: "o")
    static let contractions = (feminine: "da", masculine: "do")
    static let samePaceFormat = "Mesmo pace %@ %@ de %@"
    static let fasterFormat = "Pace %d s/km mais rápido que %@ %@ de %@"
    static let slowerFormat = "Pace %d s/km mais lento que %@ %@ de %@"
    static let heartRateHigher = ", com a FC %d bpm mais alta"
    static let heartRateLower = ", com a FC %d bpm mais baixa"
    static let heartRateSame = ", com FC parecida"
    static let fadeReading = " e queda a partir do km %d"
    static let readinessFormat = " A prontidão do dia era %d."
}
