import Charts
import Insights
import SwiftUI

struct MetricDetailView: View {
    @State private var model: MetricDetailModel
    @AppStorage(PredictionSeriesConstants.storageKey) private var storedSeries = PredictionSeriesSelection.standard.stored

    init(model: MetricDetailModel) {
        _model = State(initialValue: model)
    }

    private var availableSeries: [PredictionSeries] { model.chart.map(PredictionSeriesSelection.available) ?? [] }

    private var seriesSelection: PredictionSeriesSelection {
        PredictionSeriesSelection(stored: storedSeries).drawable(available: Set(availableSeries))
    }

    private var shownChart: MetricChartData? {
        guard let chart = model.chart, model.kind.comparesWithGarmin else { return model.chart }
        return seriesSelection.chart(chart)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                header
                DSSegmentBar(options: periodOptions, selection: Binding(
                    get: { model.period },
                    set: { period in Task { await model.select(period: period) } }
                ))
                if model.series == nil {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.top, 40)
                } else if model.hasData {
                    content
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(model.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }

    private var periodOptions: [DSSegmentOption<MetricPeriod>] {
        MetricPeriodOption.options(planStart: model.planStart).map { DSSegmentOption(value: $0.period, title: $0.title) }
    }

    private var header: some View {
        let sentence = MetricDetailText.sentence(model: model)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(model.hasData ? EvolutionText.value(model.stats?.current, EvolutionConstants.metricFormats[model.kind]) : DSTrackOvalConstants.placeholder)
                .font(BrandFonts.number(MetricDetailConstants.numberSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(MetricDetailConstants.numberScale)
            if model.series != nil {
                DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, size: DSAnswerHeadlineConstants.detailSize)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        chartBlock
        VStack(alignment: .leading, spacing: 0) {
            DSLaneGroup(title: MetricDetailConstants.periodTitle, first: true) {
                ForEach(model.statCells) { cell in
                    DSLane(title: cell.title, value: cell.value)
                }
                if let raceDay = model.raceDayText {
                    DSLane(title: EvolutionConstants.detailRaceDay, value: raceDay)
                }
                if let lastYear = seriesSelection.lastYearLine(model.lastYearText, comparesGarmin: model.kind.comparesWithGarmin) {
                    DSLane(title: EvolutionConstants.detailLastYear, detail: lastYear)
                }
            }
            if model.kind.comparesWithGarmin, model.hasGarmin, showsGarminBlock {
                garminBlock
            }
            if let reading = model.reading {
                Text(reading).font(.subheadline).foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DSSpacing.s3)
            }
            if !model.monthly.isEmpty {
                DSSectionTitle(EvolutionConstants.detailMonthly)
                    .padding(.top, DSLaneConstants.groupTop)
                    .padding(.bottom, DSLaneConstants.groupLabelBottom)
                monthlyChart
            }
        }
    }

    private var chartBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.kind.comparesWithGarmin {
                seriesToggles
            }
            if let chart = shownChart {
                MetricChart(data: chart, style: .full)
            }
            if !model.kind.comparesWithGarmin {
                Text(model.kind.comparesWithGarmin ? MetricDetailConstants.legendWithGarmin : MetricDetailConstants.legend).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(model.isLoading ? 0.5 : 1)
    }

    private var seriesToggles: some View {
        let available = availableSeries
        return DSFlowLayout(spacing: 0) {
            ForEach(available, id: \.self) { series in
                PredictionSeriesToggle(series: series, isOn: seriesSelection.contains(series)) {
                    storedSeries = seriesSelection.toggling(series, available: Set(available)).stored
                }
            }
        }
        .padding(.horizontal, -PredictionSeriesConstants.touchHorizontalPadding)
        .padding(.top, -PredictionSeriesConstants.touchVerticalPadding)
    }

    private var showsGarminBlock: Bool {
        (seriesSelection.showsTodayComparison && (model.garminToday != nil || model.garminRangeText != nil))
            || seriesSelection.lastYear(model.garminLastYear) != nil
    }

    private var garminBlock: some View {
        typealias G = GarminComparisonConstants
        return DSLaneGroup(title: G.todayLabel) {
            if seriesSelection.showsTodayComparison, let today = model.garminToday {
                DSLane(title: G.loopName, value: today.loop)
                DSLane(title: G.name, value: today.garmin, color: BrandColors.dim)
                DSLane(title: today.caption, value: today.gap, style: .text)
            }
            if seriesSelection.showsTodayComparison, let range = model.garminRangeText {
                DSLane(title: range)
            }
            if let lastYear = seriesSelection.lastYear(model.garminLastYear) {
                DSLane(title: G.lastYearTitle, value: [lastYear.loop, lastYear.garmin].compactMap { $0 }.joined(separator: G.separator), style: .text)
            }
        }
    }

    private var monthlyChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart(model.monthly) { month in
                BarMark(x: .value("Mês", month.date, unit: .month), y: .value("Média", month.value))
                    .foregroundStyle(month.id == model.monthly.last?.id ? BrandColors.text : BrandColors.neutralBar)
                    .annotation(position: .top) {
                        Text(EvolutionText.value(month.value, EvolutionConstants.metricFormats[model.kind]))
                            .font(.caption2)
                            .foregroundStyle(BrandColors.dim)
                    }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.narrow).locale(WorkoutConstants.locale))
                }
            }
            .frame(height: EvolutionConstants.monthlyChartHeight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
