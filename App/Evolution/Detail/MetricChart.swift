import Charts
import SwiftUI

struct MetricChart: View {
    let data: MetricChartData
    let style: MetricChartStyle
    var goal: Double?
    @State private var selectedDate: Date?

    private typealias G = GarminComparisonConstants

    private var selection: MetricChartSelection? {
        guard selectsDays, let selectedDate else { return nil }
        return data.selection(at: selectedDate)
    }

    private var selectsDays: Bool { isFull && data.comparesGarmin }
    private var averageColor: Color { BrandColors.text }
    private var lastYearColor: Color {
        data.comparesGarmin ? BrandColors.text.opacity(G.loopLastYearOpacity) : BrandColors.dim.opacity(0.55)
    }

    private var reversed: Bool { EvolutionConstants.reversedAxis.contains(data.kind) }
    private var isFull: Bool { style == .full }
    private var yDomain: ClosedRange<Double>? {
        guard !isFull else { return nil }
        return MetricChartDomain.extended(values: (data.average + data.daily).map(\.value), goal: goal)
    }

    var body: some View {
        Chart {
            if isFull, let band = data.normalBand, let range = data.xRange {
                RectangleMark(
                    xStart: .value("Início", range.lowerBound), xEnd: .value("Fim", range.upperBound),
                    yStart: .value("Mínimo", band.lowerBound), yEnd: .value("Máximo", band.upperBound)
                )
                .foregroundStyle(BrandColors.band.opacity(0.14))
            }
            ForEach(Array(data.projectionBand.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value("Dia", point.date), yStart: .value("Mínimo", point.low), yEnd: .value("Máximo", point.high))
                    .foregroundStyle(BrandColors.text.opacity(0.10))
            }
            ForEach(Array(data.lastYear.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", EvolutionConstants.lastYearLabel))
                    .foregroundStyle(lastYearColor)
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            ForEach(Array(data.garminLastYear.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", G.garminLastYearLegend))
                    .foregroundStyle(BrandColors.dim.opacity(G.garminLastYearOpacity))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: G.dash))
            }
            ForEach(Array(data.daily.enumerated()), id: \.offset) { _, point in
                PointMark(x: .value("Dia", point.date), y: .value("Valor", point.value))
                    .foregroundStyle(BrandColors.dim.opacity(0.45))
                    .symbolSize(10)
            }
            ForEach(Array(data.average.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", EvolutionConstants.averageLabel))
                    .foregroundStyle(averageColor)
                    .lineStyle(StrokeStyle(lineWidth: isFull ? 2 : 1.5))
            }
            ForEach(Array(data.garmin.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", G.garminLegend))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: MetricDetailConstants.garminLineWidth, lineCap: .round, dash: MetricDetailConstants.garminDash))
            }
            ForEach(Array(data.projection.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", EvolutionConstants.projectionLabel))
                    .foregroundStyle(BrandColors.text.opacity(MetricDetailConstants.projectionOpacity))
                    .lineStyle(StrokeStyle(lineWidth: isFull ? 2 : 1.5, dash: MetricDetailConstants.projectionDash))
            }
            if !isFull {
                if let goal {
                    RuleMark(y: .value("Meta", goal))
                        .foregroundStyle(BrandColors.dim)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: EvolutionConstants.featuredGoalDash))
                        .annotation(position: .top, alignment: .leading, spacing: 2) {
                            Text(EvolutionConstants.featuredGoalLabel).font(.caption2).foregroundStyle(BrandColors.dim)
                        }
                }
                if let last = data.average.last {
                    PointMark(x: .value("Dia", last.date), y: .value("Valor", last.value))
                        .foregroundStyle(BrandColors.text)
                        .symbolSize(EvolutionConstants.featuredTodayOutlineSize)
                    PointMark(x: .value("Dia", last.date), y: .value("Valor", last.value))
                        .foregroundStyle(BrandColors.accentFill)
                        .symbolSize(EvolutionConstants.featuredTodaySize)
                }
            }
            if isFull {
                RuleMark(x: .value("Hoje", data.todayDate)).foregroundStyle(BrandColors.accent)
                ForEach(data.markers) { marker in
                    RuleMark(x: .value("Prova", marker.date))
                        .foregroundStyle(BrandColors.dim.opacity(0.6))
                }
                if let point = data.raceDayPoint {
                    PointMark(x: .value("Prova", point.date), y: .value("Projetado", point.value))
                        .foregroundStyle(BrandColors.text)
                        .symbolSize(70)
                }
            }
            if let selection {
                RuleMark(x: .value("Selecionado", selection.date))
                    .foregroundStyle(BrandColors.marker)
                    .annotation(position: .top, spacing: 0, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        MetricChartSelectionBalloon(selection: selection)
                    }
                if let loop = selection.loop {
                    PointMark(x: .value("Selecionado", selection.date), y: .value("Valor", loop))
                        .foregroundStyle(BrandColors.text)
                        .symbolSize(G.selectionPointSize)
                }
                if let garmin = selection.garmin {
                    PointMark(x: .value("Selecionado", selection.date), y: .value("Valor", garmin))
                        .foregroundStyle(BrandColors.dim)
                        .symbolSize(G.selectionPointSize)
                }
            }
        }
        .chartXSelection(value: selectsDays ? $selectedDate : .constant(nil))
        .modifier(MetricChartYScale(domain: yDomain, reversed: reversed))
        .chartXAxis {
            if isFull {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits).locale(WorkoutConstants.locale))
                }
            } else {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).locale(WorkoutConstants.locale))
                        .foregroundStyle(BrandColors.dim)
                }
            }
        }
        .chartYAxis {
            if isFull {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(EvolutionText.value(number, EvolutionConstants.metricFormats[data.kind]))
                        }
                    }
                }
            } else {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(EvolutionText.value(number, EvolutionConstants.metricFormats[data.kind])).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
            }
        }
        .frame(height: isFull ? EvolutionConstants.detailChartHeight : EvolutionConstants.featuredChartHeight)
    }
}
