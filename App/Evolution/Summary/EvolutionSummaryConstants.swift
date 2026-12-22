import CoreGraphics
import Insights

enum EvolutionSummaryConstants {
    static let indicatorsTitle = "Indicadores"
    static let comparisonTitles: [MetricPeriod: String] = [
        .sixMonths: "vs. 6 meses atrás", .oneYear: "vs. 1 ano atrás", .twoYears: "vs. 2 anos atrás",
        .all: "vs. o começo", .plan: "vs. início do plano",
    ]
    static let achievements = "Conquistas"
    static let badges = "selos"
    static let challengeFormat = "desafio da semana %d/%d"
    static let shownBadges = 5
    static let joiner = " · "
    static let firstSyncPrimary = "Ainda sem histórico."
    static let firstSyncSecondary = "Trazendo 180 dias da Garmin."

    static let raceToday = "Prova hoje"
    static let raceDayFormat = "d 'de' MMMM"
    static let raceFormat = "Prova em %@ · %d dias"
    static let raceTomorrowFormat = "Prova em %@ · 1 dia"
    static let raceChipFormat = "Prova, %@"
    static let raceSymbol = "flag.fill"
    static let goalWithoutDate = "Meta sem data"
    static let goalUntilFormat = "Meta até %@"
    static let predictionToday = "Previsão hoje"
    static let targetFormat = "→ %@"
    static let targetLabel = "alvo"
    static let recordLabel = "recorde"
    static let ruleFormat = "%@ %@"
    static let remainingFormat = "faltam %@"
    static let onTarget = "no alvo"
    static let beyondTargetFormat = "%@ abaixo do alvo"
    static let changeCaptions: [MetricPeriod: String] = [
        .sixMonths: "em 6 meses", .oneYear: "em 1 ano", .twoYears: "em 2 anos", .all: "desde o começo", .plan: "no plano",
    ]

    static let metersPerKilometer = 1_000.0
    static let distanceTolerance = 0.02
    static let distanceKinds: Set<MetricKind> = [.prediction5k, .prediction10k, .predictionHalf, .predictionFull]
    static let predictionLabels: [MetricKind: String] = [
        .prediction1k: "1 km", .prediction3k: "3 km", .prediction5k: "5 km", .prediction10k: "10 km",
        .predictionHalf: "21,1 km", .predictionFull: "42,2 km",
    ]
    static let gridIndicators: [IndicatorKind] = [.thresholdPace, .zone2Pace, .vo2max, .fitness]
    static let gridColumns = 2

    static let blockSpacing: CGFloat = 22
    static let columnSpacing: CGFloat = 32
    static let loadingOpacity = 0.5
    static let heroSize: CGFloat = 48
    static let targetSize: CGFloat = 24
    static let chipScale = 0.7
    static let chipPadding: CGFloat = 8
    static let chartHeight: CGFloat = 180
    static let pointLimit = 180
    static let domainPadding = 0.12
    static let minimumDomainPadding = 5.0
    static let longPeriodSeconds = 250.0 * 86_400
    static let yearMarks = 5
    static let areaOpacity = 0.13
    static let lineWidth: CGFloat = 2.5
    static let ruleWidth: CGFloat = 1.5
    static let ruleDash: [CGFloat] = [5, 4]
    static let ruleLabelSpacing: CGFloat = 2
    static let todaySize: CGFloat = 70
    static let tileValueSize: CGFloat = 26
    static let sparklineHeight: CGFloat = 38
    static let sparklineWidth: CGFloat = 2
    static let sparklineDot: CGFloat = 8
}
