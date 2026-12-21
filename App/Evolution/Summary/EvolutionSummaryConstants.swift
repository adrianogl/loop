import Foundation
import Insights

enum EvolutionSummaryConstants {
    static let goalTitle = "Meta"
    static let predictionsTitle = "Previsões"
    static let indicatorsTitle = "Indicadores · vs. 3 meses atrás"
    static let racesTitle = "Provas e recordes"
    static let noIndicatorValue = "sem dado"
    static let moreTitle = "Mais"
    static let allRaces = "Todas as provas e metas"
    static let running = "Corrida"
    static let runningDetail = "ritmo, volume, zonas"
    static let achievements = "Conquistas"
    static let strength = "Força"
    static let strengthPerWeekFormat = "%@ sessões/sem"
    static let achievementsFormat = "%d de %d"
    static let challengeFormat = "desafio %d/%d"
    static let joiner = " · "
    static let newRaceOrGoal = "Nova prova ou meta"
    static let newRaceOrGoalSymbol = "plus"
    static let windowed = "últimos 28 dias"
    static let record = "RP"
    static let noGoal = "Nenhuma meta"
    static let newGoal = "Nova meta"
    static let noRace = "Nenhuma prova cadastrada"
    static let newRace = "Nova prova"
    static let firstSyncPrimary = "Ainda sem histórico."
    static let firstSyncSecondary = "Trazendo 180 dias da Garmin."
    static let racesShown = 3
    static let blockSpacing: Double = 22
    static let racesURL = "loop://provas"
    static let goalDistanceTolerance = 0.02
    static let predictionKinds: [MetricKind] = [.prediction5k, .prediction10k, .predictionHalf, .predictionFull]
    static let predictionLabels: [MetricKind: String] = [
        .prediction1k: "1 km", .prediction3k: "3 km", .prediction5k: "5 km", .prediction10k: "10 km",
        .predictionHalf: "21,1 km", .predictionFull: "42,2 km",
    ]
}
