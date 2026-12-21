import Foundation
import Insights

enum EvolutionRunningConstants {
    static let title = "Corrida"
    static let groupTitle = "No grupo"
    static let predictionsTitle = "Previsões · loop × Garmin"
    static let recordsTitle = "Recordes pessoais"
    static let featuredSize: Double = 52
    static let featuredScale = 0.6
    static let sparklineWidth: Double = 56
    static let sparklineHeight: Double = 18
    static let sentenceFormat = "%@ %@."
    static let noChangeFormat = "%@ sem mudança."
    static let predictionFormat = "%@ em %@."
    static let garminFormat = "Garmin diz %@."
    static let pairFormat = "%@ · %@"
    static let featuredPrediction = MetricKind.prediction10k
    static let groupStorageKey = "evolucao-grupo"
}
