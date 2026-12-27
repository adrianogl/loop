import Charts
import LoopCore
import SwiftUI

struct EvolutionForecastChart: View {
    let distance: EvolutionDistance
    let selectedIndex: Int?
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
        .accessibilityValue((selectedIndex.map { distance.points[$0] } ?? distance.points.last).map(T.spoken) ?? "")
        .accessibilityAdjustableAction { direction in
            let current = selectedIndex ?? distance.points.count - 1
            let next = direction == .increment ? current + 1 : current - 1
            if distance.points.indices.contains(next) { onSelect(next) }
        }
    }

    private func chart(_ scale: EvolutionForecastScale) -> some View {
        Chart {
            line(bottom: scale.domain.upperBound)
            if let record = distance.record {
                rule(EvolutionForecastSeries.rule(record, in: scale.domain), label: S.recordLabel, alignment: .trailing, color: BrandColors.record)
            }
            if let target = distance.target {
                rule(EvolutionForecastSeries.rule(target, in: scale.domain), label: S.targetLabel, alignment: .leading, color: BrandColors.accent)
            }
            races
            if let last = distance.points.last {
                PointMark(x: .value("Dia", last.date), y: .value("Previsão", last.value))
                    .foregroundStyle(BrandColors.accentFill)
                    .symbolSize(C.todaySize)
            }
            selection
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
                    .onTapGesture { select(at: $0, proxy: proxy, geometry: geometry) }
                    .gesture(HorizontalDragGesture { select(at: $0, proxy: proxy, geometry: geometry) })
            }
        }
        .frame(height: C.chartHeight)
        .padding(.top, C.balloonHeight + C.balloonSpacing)
        .dynamicTypeSize(...C.largestChartType)
    }

    private func select(at location: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) {
        guard let frame = proxy.plotFrame else { return }
        let x = min(max(location.x - geometry[frame].minX, 0), geometry[frame].width)
        guard let date = proxy.value(atX: x, as: Date.self), let index = EvolutionForecastSeries.nearest(distance.points, to: date) else { return }
        onSelect(index)
    }

    @ChartContentBuilder
    private func line(bottom: Double) -> some ChartContent {
        ForEach(distance.points) { point in
            AreaMark(x: .value("Dia", point.date), yStart: .value("Base", bottom), yEnd: .value("Previsão", point.value))
                .interpolationMethod(.monotone)
                .foregroundStyle(BrandColors.fitness.opacity(C.areaOpacity))
        }
        ForEach(distance.points) { point in
            LineMark(x: .value("Dia", point.date), y: .value("Previsão", point.value))
                .interpolationMethod(.monotone)
                .foregroundStyle(BrandColors.fitness)
                .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
        }
    }

    private var races: some ChartContent {
        ForEach(distance.events.filter { $0.kind == .race }, id: \.day) { event in
            PointMark(x: .value("Dia", event.day.chartDate), y: .value("Previsão", event.seconds))
                .symbol { dot(fill: BrandColors.background, border: BrandColors.fitness, size: C.raceEventSize) }
                .annotation(position: .bottom, spacing: C.raceLabelSpacing) {
                    Text(C.raceLabel).font(.caption2.weight(.semibold)).foregroundStyle(BrandColors.text)
                }
        }
    }

    @ChartContentBuilder
    private var selection: some ChartContent {
        if let point = selectedIndex.map({ distance.points[$0] }) {
            RuleMark(x: .value("Dia", point.date))
                .foregroundStyle(BrandColors.text.opacity(C.guideOpacity))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, spacing: C.balloonSpacing, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                    EvolutionForecastBalloon(point: point)
                }
            PointMark(x: .value("Dia", point.date), y: .value("Previsão", point.value))
                .symbol { dot(fill: BrandColors.fitness, border: BrandColors.background, size: C.selectedEventSize) }
        }
    }

    private func dot(fill: Color, border: Color, size: CGFloat) -> some View {
        Circle().fill(fill).overlay(Circle().strokeBorder(border, lineWidth: C.eventLineWidth)).frame(width: size, height: size)
    }

    private func rule(_ rule: EvolutionForecastRule, label: String, alignment: Alignment, color: Color) -> some ChartContent {
        RuleMark(y: .value(label, rule.value))
            .foregroundStyle(color)
            .lineStyle(StrokeStyle(lineWidth: C.ruleWidth, dash: C.ruleDash))
            .annotation(position: rule.isBelow ? .bottom : .top, alignment: alignment, spacing: C.ruleLabelSpacing) {
                Text(String(format: S.ruleFormat, label, WorkoutListModel.clockText(rule.value)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
            }
    }
}
