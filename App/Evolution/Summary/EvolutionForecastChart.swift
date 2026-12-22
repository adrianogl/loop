import Charts
import LoopCore
import SwiftUI
import WorkoutAnalysis

struct EvolutionForecastChart: View {
    let distance: EvolutionDistance

    private typealias C = EvolutionSummaryConstants

    private var domain: ClosedRange<Double> {
        let values = distance.points.map(\.value) + [distance.today, distance.target, distance.record].compactMap { $0 }
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let padding = max((high - low) * C.domainPadding, C.minimumDomainPadding)
        return (low - padding)...(high + padding)
    }

    private var spansYears: Bool {
        guard let first = distance.points.first?.date, let last = distance.points.last?.date else { return false }
        return last.timeIntervalSince(first) > C.longPeriodSeconds
    }

    var body: some View {
        Chart {
            ForEach(distance.points) { point in
                AreaMark(x: .value("Dia", point.date), yStart: .value("Base", domain.upperBound), yEnd: .value("Previsão", point.value))
                    .foregroundStyle(BrandColors.fitness.opacity(C.areaOpacity))
            }
            ForEach(distance.points) { point in
                LineMark(x: .value("Dia", point.date), y: .value("Previsão", point.value))
                    .foregroundStyle(BrandColors.fitness)
                    .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
            }
            if let record = distance.record {
                rule(record, label: C.recordLabel, color: BrandColors.record)
            }
            if let target = distance.target {
                rule(target, label: C.targetLabel, color: BrandColors.accent)
            }
            if let last = distance.points.last {
                PointMark(x: .value("Dia", last.date), y: .value("Previsão", last.value))
                    .foregroundStyle(BrandColors.accentFill)
                    .symbolSize(C.todaySize)
            }
        }
        .modifier(MetricChartYScale(domain: domain, reversed: true))
        .chartYAxis(.hidden)
        .chartXAxis {
            if spansYears {
                AxisMarks(values: .automatic(desiredCount: C.yearMarks)) { value in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(EvolutionSummaryText.monthAndYear(Day.today(now: date))).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
            } else {
                AxisMarks(values: .stride(by: .month)) { value in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(EvolutionSummaryText.month(Day.today(now: date))).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
            }
        }
        .frame(height: C.chartHeight)
        .accessibilityHidden(true)
    }

    private func rule(_ value: Double, label: String, color: Color) -> some ChartContent {
        RuleMark(y: .value(label, value))
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: C.ruleWidth, dash: C.ruleDash))
            .annotation(position: .top, alignment: .leading, spacing: C.ruleLabelSpacing) {
                Text(String(format: C.ruleFormat, label, WorkoutFormat.clock(value)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
            }
    }
}
