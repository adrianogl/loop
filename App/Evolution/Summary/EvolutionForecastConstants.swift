import Insights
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
    static let balloonHeight: CGFloat = 46
    static let balloonValueSize: CGFloat = 20
    static let balloonSpacing: CGFloat = 6
    static let guideOpacity = 0.55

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

    static let dayFormat = "d MMM yyyy"

    static let chartLabelFormat = "Gráfico da previsão de %@"
    static let pointValueFormat = "%@, previsão de %@"
}
