import Charts
import Insights
import SwiftUI

struct MetricDetailView: View {
    @State private var model: MetricDetailModel
    let reference: ForecastReference
    @AppStorage(PredictionSeriesConstants.storageKey) private var storedSeries = PredictionSeriesSelection.standard.stored

    init(model: MetricDetailModel, reference: ForecastReference = ForecastReference()) {
        _model = State(initialValue: model)
        self.reference = reference
    }

    private var availableSeries: [PredictionSeries] { model.forecast.map(PredictionSeriesSelection.available) ?? [] }

    private var seriesSelection: PredictionSeriesSelection {
        PredictionSeriesSelection(stored: storedSeries).drawable(available: Set(availableSeries))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                header
                MetricPeriodBar(period: model.period, planStart: model.planStart) { period in Task { await model.select(period: period) } }
                if model.series == nil {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.top, MetricDetailConstants.loaderTop)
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

    @ViewBuilder
    private var header: some View {
        if model.kind.predictionMeters != nil {
            ForecastDetailHeader(
                isRace: reference.isRace, caption: reference.caption, value: number,
                sentence: model.series == nil ? nil : ForecastDetailText.sentence(today: model.forecast?.today, change: model.stats?.change, period: model.loadedPeriod)
            )
        } else {
            ForecastDetailHeader(isRace: false, caption: nil, value: number, sentence: model.series == nil ? nil : MetricDetailText.sentence(model: model))
        }
    }

    private var number: String {
        model.hasData ? EvolutionText.value(model.stats?.current, EvolutionConstants.metricFormats[model.kind]) : DSTrackOvalConstants.placeholder
    }

    @ViewBuilder
    private var content: some View {
        chartBlock
        VStack(alignment: .leading, spacing: 0) {
            DSLaneGroup(title: MetricDetailConstants.periodTitle, first: true) {
                if let forecast = model.forecast {
                    ForecastLanes(lanes: ForecastDetailText.lanes(today: forecast.today, change: model.stats?.change, reference: reference, tracksRecord: true))
                }
                ForEach(model.statCells) { cell in
                    DSLane(title: cell.title, value: cell.value)
                }
                if let lastYear = seriesSelection.lastYearLine(model.lastYearText, comparesGarmin: model.kind.comparesWithGarmin) {
                    DSLane(title: EvolutionConstants.detailLastYear, detail: lastYear)
                }
            }
            if model.kind.comparesWithGarmin, model.hasGarmin, showsGarminBlock {
                garminBlock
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
            if let forecast = model.forecast {
                seriesToggles
                EvolutionForecastChart(data: seriesSelection.chart(forecast), reference: reference).id(model.period)
            } else if let chart = model.chart {
                MetricChart(data: chart, style: .full)
                if let rule = model.series?.trendRule {
                    Text(MetricDetailText.legend(rule: rule, chart: chart))
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            DSExplanationText(items: MetricDetailText.explanation(model.kind)).padding(.top, DSSpacing.s2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(model.isLoading ? MetricDetailConstants.loadingOpacity : 1)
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
