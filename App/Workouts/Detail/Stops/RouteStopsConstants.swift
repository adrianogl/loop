import CoreGraphics
import WorkoutAnalysis

enum RouteStopsConstants {
    static let visibleStops = 4
    static let pinSize: CGFloat = 26
    static let pinTextSize: CGFloat = 15
    static let pinBorder: CGFloat = 1.5
    static let valueSize: CGFloat = 20
    static let ruleWidth: CGFloat = 2
    static let ruleDash: [CGFloat] = [3, 3]
    static let kilometerFormat = "km %@"
    static let summaryOneFormat = "1 parada, %@"
    static let summaryFormat = "%d paradas, %@"
    static let restOne = "1 descanso do treino"
    static let restFormat = "%d descansos do treino"
    static let noUnplanned = "nenhuma parada fora do plano"
    static let unplannedOne = "1 parada fora do plano"
    static let unplannedFormat = "%d paradas fora do plano"
    static let moreOne = "Ver mais 1 parada"
    static let moreFormat = "Ver mais %d paradas"
    static let less = "Ver menos"
    static let pinSeparator = "· "
    static let pinAccessibilityFormat = "Parada %@"
    static let mapAccessibilityFormat = "Mapa do percurso, %@"
    static let mapAccessibility = "Mapa do percurso"
    static let reasons: [WorkoutStopReason: String] = [
        .plannedRest: "descanso do treino",
        .crossing: "cruzamento",
        .habitual: "lugar onde você costuma parar",
        .unknown: "sem motivo identificado",
    ]
}
