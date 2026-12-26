import Insights

enum EvolutionChatContextConstants {
    static let bodyKinds: Set<MetricKind> = [.restingHeartRate, .hrv, .sleep, .bodyBattery]
    static let deltaFormat = ", variação %@"
    static let goalFormat = ", meta %@"
    static let predictionFormat = "Previsão de hoje para %@: %@."
    static let raceGoalFormat = "Meta da prova: %@."
    static let countdownFormat = "Prova em %d dias."
    static let recordFormat = "%@: %@ em %@"
    static let currentFormat = "atual %@"
    static let averageFormat = "média %@"
    static let rangeFormat = "mínimo %@ e máximo %@"
    static let changeFormat = "variação no período %@"
    static let zoneWeekFormat = "semana de %d/%d: "
    static let zoneWeeks = 6
}
