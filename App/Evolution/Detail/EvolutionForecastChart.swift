import Charts
import LoopCore
import SwiftUI

struct EvolutionForecastChart: View {
    let data: ForecastChartData
    let reference: ForecastReference
    @State private var selectedDate: Date?

    private typealias C = EvolutionForecastConstants
    private typealias G = GarminComparisonConstants
    private typealias S = EvolutionSummaryConstants
    private typealias T = EvolutionForecastText

    init(data: ForecastChartData, reference: ForecastReference, selectedDate: Date? = nil) {
        self.data = data
        self.reference = reference
        _selectedDate = State(initialValue: selectedDate)
    }

    private var selection: ForecastSelection? { selectedDate.flatMap(data.selection) }

    private var spansYears: Bool {
        guard let first = data.selectable.first?.date, let last = data.selectable.last?.date else { return false }
        return last.timeIntervalSince(first) > C.longPeriodSeconds
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(C.faster).font(.caption2).foregroundStyle(BrandColors.dim)
            chart(data.scale(reference: reference))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: C.chartLabelFormat, data.label))
        .accessibilityValue((selection ?? data.selectable.last.flatMap { data.selection(at: $0.date) }).map(T.spoken) ?? "")
        .accessibilityAdjustableAction { direction in
            let points = data.selectable
            let current = selectedDate.flatMap { EvolutionForecastSeries.nearest(points, to: $0) } ?? points.count - 1
            let next = direction == .increment ? current + 1 : current - 1
            if points.indices.contains(next) { selectedDate = points[next].date }
        }
    }

    private func chart(_ scale: EvolutionForecastScale) -> some View {
        Chart {
            comparisons
            line(bottom: scale.domain.upperBound)
            if let record = reference.record {
                rule(EvolutionForecastSeries.rule(record, in: scale.domain), label: S.recordLabel, alignment: .trailing, color: BrandColors.record)
            }
            if let target = reference.target {
                rule(EvolutionForecastSeries.rule(target, in: scale.domain), label: S.targetLabel, alignment: .leading, color: BrandColors.accent)
            }
            races(scale)
            if let last = data.loop.last {
                PointMark(x: .value("Dia", last.date), y: .value("Previsão", last.value))
                    .foregroundStyle(BrandColors.accentFill)
                    .symbolSize(C.todaySize)
            }
            selectionMarks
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
        guard let date = proxy.value(atX: x, as: Date.self) else { return }
        selectedDate = data.selection(at: date)?.date
    }

    @ChartContentBuilder
    private var comparisons: some ChartContent {
        series(data.loopLastYear, name: G.loopLastYearLegend, color: BrandColors.fitness.opacity(G.loopLastYearOpacity), style: StrokeStyle(lineWidth: 1))
        series(data.garminLastYear, name: G.garminLastYearLegend, color: BrandColors.dim.opacity(G.garminLastYearOpacity), style: StrokeStyle(lineWidth: 1, dash: G.dash))
        series(
            data.garmin, name: G.garminLegend, color: BrandColors.dim,
            style: StrokeStyle(lineWidth: MetricDetailConstants.garminLineWidth, lineCap: .round, dash: MetricDetailConstants.garminDash)
        )
    }

    private func series(_ points: [ChartPoint], name: String, color: Color, style: StrokeStyle) -> some ChartContent {
        ForEach(points) { point in
            LineMark(x: .value("Dia", point.date), y: .value("Previsão", point.value), series: .value("Série", name))
                .foregroundStyle(color)
                .lineStyle(style)
        }
    }

    @ChartContentBuilder
    private func line(bottom: Double) -> some ChartContent {
        ForEach(data.loop) { point in
            AreaMark(x: .value("Dia", point.date), yStart: .value("Base", bottom), yEnd: .value("Previsão", point.value))
                .interpolationMethod(.monotone)
                .foregroundStyle(BrandColors.fitness.opacity(C.areaOpacity))
        }
        ForEach(data.loop) { point in
            LineMark(x: .value("Dia", point.date), y: .value("Previsão", point.value), series: .value("Série", G.loopLegend))
                .interpolationMethod(.monotone)
                .foregroundStyle(BrandColors.fitness)
                .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
        }
    }

    private func races(_ scale: EvolutionForecastScale) -> some ChartContent {
        let labelled = data.labelledRaces
        return ForEach(data.races) { race in
            PointMark(x: .value("Dia", race.date), y: .value("Previsão", race.value))
                .symbol {
                    dot(fill: BrandColors.background, border: BrandColors.fitness, size: C.raceEventSize)
                        .overlay {
                            if labelled.contains(race.date) {
                                Text(C.raceLabel)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(BrandColors.text)
                                    .fixedSize()
                                    .offset(y: EvolutionForecastSeries.rule(race.value, in: scale.domain).isBelow ? C.raceLabelOffset : -C.raceLabelOffset)
                            }
                        }
                }
        }
    }

    @ChartContentBuilder
    private var selectionMarks: some ChartContent {
        if let selection {
            RuleMark(x: .value("Dia", selection.date))
                .foregroundStyle(BrandColors.text.opacity(C.guideOpacity))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, spacing: C.balloonSpacing, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                    EvolutionForecastBalloon(selection: selection)
                }
            if let garmin = selection.garmin {
                PointMark(x: .value("Dia", selection.date), y: .value("Previsão", garmin))
                    .foregroundStyle(BrandColors.dim)
                    .symbolSize(G.selectionPointSize)
            }
            if let loop = selection.loop {
                PointMark(x: .value("Dia", selection.date), y: .value("Previsão", loop))
                    .symbol { dot(fill: BrandColors.fitness, border: BrandColors.background, size: C.selectedEventSize) }
            }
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
