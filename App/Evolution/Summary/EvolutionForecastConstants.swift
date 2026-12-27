import Insights
import Metrics
import SwiftUI

enum EvolutionForecastConstants {
    static let timeSize: CGFloat = 26
    static let raceTimeSize: CGFloat = 34
    static let targetSize: CGFloat = 20
    static let minimumScale = 0.7
    static let columns = 2
    static let selectedBorderWidth: CGFloat = 1.5
    static let borderWidth: CGFloat = 1

    static let sparklineHeight: CGFloat = 34
    static let sparklineWidth: CGFloat = 2
    static let sparklineDot: CGFloat = 8
    static let sparklineInset: CGFloat = 2

    static let chartHeight: CGFloat = 236
    static let lineWidth: CGFloat = 2.5
    static let areaOpacity = 0.13
    static let ruleWidth: CGFloat = 1.5
    static let ruleDash: [CGFloat] = [5, 4]
    static let ruleLabelSpacing: CGFloat = 2
    static let ruleLabelFraction = 0.1
    static let todaySize: CGFloat = 80
    static let todayPadding: CGFloat = 8
    static let largestChartType = DynamicTypeSize.xxLarge
    static let raceEventSize: CGFloat = 10
    static let raceLabelSpacing: CGFloat = 2
    static let raceLabel = "prova"
    static let selectedEventSize: CGFloat = 13
    static let eventLineWidth: CGFloat = 2
    static let infoDot: CGFloat = 10

    static let minimumSpanFraction = 0.016
    static let spanPadding = 1.16
    static let axisIntervals = 5.3
    static let axisSteps: [Double] = [5, 10, 15, 30, 60, 120, 180, 300]
    static let fallbackAxisStep = 600.0
    static let longPeriodSeconds = 250.0 * 86_400
    static let yearMarks = 5

    static let faster = "↑ mais rápido"
    static let stable = "estável"
    static let fasterFormat = "%@ mais rápida"
    static let slowerFormat = "%@ mais lenta"
    static let recordBeatFormat = "★ %@ abaixo do RP"
    static let recordAboveFormat = "%@ acima do RP"
    static let recordEqual = "igual ao RP"
    static let recordMissing = "sem RP ainda"
    static let goalFormat = "alvo %@ · %@"
    static let minutesFormat = "%dmin%02d"
    static let secondsFormat = "%d\u{00A0}s"

    static let eventNames: [EffortKind: String] = [
        .race: "Prova de %@ km", .threshold: "Limiar %@ km", .interval: "VO2 %@ km", .split5k: "Corrida de %@ km", .split1k: "Corrida de %@ km",
    ]
    static let eventShortNames: [EffortKind: String] = [
        .race: "Prova", .threshold: "Limiar", .interval: "VO2", .split5k: "Corrida", .split1k: "Corrida",
    ]
    static let expiredEvent = "Treino antigo saiu da conta"
    static let eventDayFormat = "d MMM yyyy"
    static let halfKilometers = 21.1
    static let marathonKilometers = 42.2
    static let raceTolerance = 0.02

    static let chartLabelFormat = "Gráfico da previsão de %@"
    static let eventValueFormat = "%@, %@, %@, %@"
    static let noEvents = "Nenhum treino mudou a previsão no período"
}
