import Charts
import LoopCore
import SwiftUI

struct EvolutionForecastChart: View {
    let distance: EvolutionDistance
    let eventIndex: Int?
    let onSelect: (Int) -> Void

    private typealias C = EvolutionForecastConstants
    private typealias S = EvolutionSummaryConstants
    private typealias T = EvolutionForecastText

    private var spansYears: Bool {
        guard let first = distance.points.first?.date, let last = distance.points.last?.date else { return false }
        return last.timeIntervalSince(first) > C.longPeriodSeconds
    }

    var body: some View {
        let scale = EvolutionForecastSeries.scale(distance, includesRules: true)
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(C.faster).font(.caption2).foregroundStyle(BrandColors.dim)
            chart(scale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: C.chartLabelFormat, distance.label))
        .accessibilityValue(eventIndex.map { T.spoken(distance.events[$0]) } ?? C.noEvents)
        .accessibilityAdjustableAction { direction in
            guard let eventIndex else { return }
            let next = direction == .increment ? eventIndex + 1 : eventIndex - 1
            if distance.events.indices.contains(next) { onSelect(next) }
        }
    }

    private func chart(_ scale: EvolutionForecastScale) -> some View {
        Chart {
            line(bottom: scale.domain.upperBound)
            if let record = distance.record {
                rule(EvolutionForecastSeries.rule(record, avoiding: nil, in: scale.domain), label: S.recordLabel, color: BrandColors.record)
            }
            if let target = distance.target {
                rule(EvolutionForecastSeries.rule(target, avoiding: distance.record, in: scale.domain), label: S.targetLabel, color: BrandColors.accent)
            }
            events
            if let last = distance.points.last {
                PointMark(x: .value("Dia", last.date), y: .value("Previsão", last.value))
                    .foregroundStyle(BrandColors.accentFill)
                    .symbolSize(C.todaySize)
            }
        }
        .modifier(MetricChartYScale(domain: scale.domain, reversed: true))
        .chartXScale(range: .plotDimension(endPadding: C.todayPadding))
        .chartYAxis {
            AxisMarks(position: .trailing, values: scale.marks) { value in
                AxisGridLine().foregroundStyle(BrandColors.line)
                AxisValueLabel {
                    if let seconds = value.as(Double.self) {
                        Text(WorkoutListModel.clockText(seconds)).monospacedDigit().foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: spansYears ? .automatic(desiredCount: C.yearMarks) : .stride(by: .month)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        let day = Day.today(now: date)
                        Text(spansYears ? EvolutionSummaryText.monthAndYear(day) : EvolutionSummaryText.month(day)).foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let frame = proxy.plotFrame, let date = proxy.value(atX: location.x - geometry[frame].minX, as: Date.self),
                              let index = EvolutionForecastSeries.nearest(distance.events, to: date) else { return }
                        onSelect(index)
                    }
            }
        }
        .frame(height: C.chartHeight)
        .dynamicTypeSize(...C.largestChartType)
    }

    @ChartContentBuilder
    private func line(bottom: Double) -> some ChartContent {
        ForEach(distance.points) { point in
            AreaMark(x: .value("Dia", point.date), yStart: .value("Base", bottom), yEnd: .value("Previsão", point.value))
                .interpolationMethod(.stepEnd)
                .foregroundStyle(BrandColors.fitness.opacity(C.areaOpacity))
        }
        ForEach(distance.points) { point in
            LineMark(x: .value("Dia", point.date), y: .value("Previsão", point.value))
                .interpolationMethod(.stepEnd)
                .foregroundStyle(BrandColors.fitness)
                .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
        }
    }

    private var events: some ChartContent {
        ForEach(Array(distance.events.enumerated()), id: \.element.day) { index, event in
            let isSelected = index == eventIndex
            PointMark(x: .value("Dia", event.day.chartDate), y: .value("Previsão", event.seconds))
                .symbol {
                    Circle()
                        .fill(isSelected ? BrandColors.fitness : BrandColors.background)
                        .overlay(Circle().strokeBorder(BrandColors.fitness, lineWidth: C.eventLineWidth))
                        .frame(width: isSelected ? C.selectedEventSize : C.eventSize, height: isSelected ? C.selectedEventSize : C.eventSize)
                }
        }
    }

    private func rule(_ rule: EvolutionForecastRule, label: String, color: Color) -> some ChartContent {
        RuleMark(y: .value(label, rule.value))
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: C.ruleWidth, dash: C.ruleDash))
            .annotation(position: rule.isBelow ? .bottom : .top, alignment: rule.isTrailing ? .trailing : .leading, spacing: C.ruleLabelSpacing) {
                Text(String(format: S.ruleFormat, label, WorkoutListModel.clockText(rule.value)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
            }
    }
}
