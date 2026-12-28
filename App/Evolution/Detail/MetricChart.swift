import Charts
import SwiftUI

struct MetricChart: View {
    let data: MetricChartData
    let style: MetricChartStyle
    var goal: Double?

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
            ForEach(Array(data.lastYear.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", EvolutionConstants.lastYearLabel))
                    .foregroundStyle(BrandColors.dim.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            ForEach(Array(data.daily.enumerated()), id: \.offset) { _, point in
                PointMark(x: .value("Dia", point.date), y: .value("Valor", point.value))
                    .foregroundStyle(BrandColors.dim.opacity(0.45))
                    .symbolSize(10)
            }
            ForEach(Array(data.average.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Valor", point.value), series: .value("Série", EvolutionConstants.averageLabel))
                    .foregroundStyle(BrandColors.text)
                    .lineStyle(StrokeStyle(lineWidth: isFull ? 2 : 1.5))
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
            }
        }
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
