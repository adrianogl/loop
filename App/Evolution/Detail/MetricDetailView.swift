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
            VStack(alignment: .leading, spacing: 12) {
                periodPicker
                if model.series == nil {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.top, 40)
                } else if !model.hasData {
                    DSEmptyState(symbol: EvolutionConstants.detailNoDataSymbol, title: EvolutionConstants.detailNoDataTitle, text: EvolutionConstants.detailNoData)
                        .brandCard()
                } else {
                    content
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(BrandBackground())
        .navigationTitle(model.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }

    private var periodPicker: some View {
        Picker(EvolutionConstants.periodLabel, selection: Binding(
            get: { model.period },
            set: { period in Task { await model.select(period: period) } }
        )) {
            ForEach(MetricPeriodOption.options(planStart: model.planStart), id: \.period) { option in
                Text(option.title).tag(option.period)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var content: some View {
        statsCard
        section(EvolutionConstants.detailChartTitle)
        chartCard
        if !model.monthly.isEmpty {
            section(EvolutionConstants.detailMonthly)
            monthlyCard
        }
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop - 12)
            .padding(.bottom, DSSpacing.sectionBottom - 12)
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                ForEach(model.statCells) { cell in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(cell.value)
                            .font(BrandFonts.number(cell.title == EvolutionConstants.detailCurrent ? 26 : 20))
                            .foregroundStyle(cell.title == EvolutionConstants.detailCurrent ? BrandColors.accent : BrandColors.text)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        Text(cell.title).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let change = model.change {
                DSDelta(
                    text: change.trend == .same ? EvolutionConstants.noChange : change.text + EvolutionConstants.periodSuffix,
                    trend: change.trend.shown,
                    font: .subheadline.weight(.semibold)
                )
            }
            if let raceDay = model.raceDayText {
                HStack(spacing: 6) {
                    Text(EvolutionConstants.detailRaceDay).font(.caption).foregroundStyle(BrandColors.dim)
                    Text(raceDay).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                }
            }
            if let lastYear = seriesSelection.lastYearLine(model.lastYearText, comparesGarmin: model.kind.comparesWithGarmin) {
                (Text(EvolutionConstants.detailLastYear + ": ").foregroundStyle(BrandColors.dim) + Text(lastYear).foregroundStyle(BrandColors.text))
                    .font(.caption)
            }
            if model.kind.comparesWithGarmin, model.hasGarmin, showsGarminBlock {
                garminBlock
            }
            if let reading = model.reading {
                Divider().overlay(BrandColors.line)
                Text(reading).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.kind.comparesWithGarmin {
                seriesToggles
            }
            if let chart = shownChart {
                MetricChart(data: chart, style: .full)
            }
            if !model.kind.comparesWithGarmin {
                DSFlowLayout(spacing: DSSpacing.s3) {
                    DSLegendItem(text: EvolutionConstants.averageLabel, color: BrandColors.text)
                    DSLegendItem(text: EvolutionConstants.projectionLabel, color: BrandColors.accent, mark: .dashed)
                    DSLegendItem(text: EvolutionConstants.lastYearLabel, color: BrandColors.dim)
                    if !(model.chart?.markers.isEmpty ?? true) {
                        DSLegendItem(text: EvolutionConstants.raceLegend, color: BrandColors.race)
                    }
                }
            }
            if let markers = shownChart?.markers, !markers.isEmpty {
                DSFlowLayout(spacing: 6) {
                    ForEach(markers) { marker in
                        DSChip(text: String(format: EvolutionConstants.raceMarkerFormat, marker.name, marker.date.formatted(.dateTime.month(.abbreviated).year(.twoDigits).locale(WorkoutConstants.locale))), tone: .race)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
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
        VStack(alignment: .leading, spacing: 8) {
            Divider().overlay(BrandColors.line)
            if seriesSelection.showsTodayComparison, let today = model.garminToday {
                DSCardLabel(GarminComparisonConstants.todayLabel)
                HStack(alignment: .top) {
                    garminCell(value: today.loop, title: GarminComparisonConstants.loopName, color: BrandColors.accent)
                    garminCell(value: today.garmin, title: GarminComparisonConstants.name, color: BrandColors.garmin)
                    garminCell(value: today.gap, title: today.caption, color: BrandColors.text)
                }
            }
            if seriesSelection.showsTodayComparison, let range = model.garminRangeText {
                Text(range).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
            if let lastYear = seriesSelection.lastYear(model.garminLastYear) {
                garminLastYearLine(lastYear).font(.caption)
            }
        }
    }

    private func garminCell(value: String, title: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(BrandFonts.number(20))
                .foregroundStyle(color)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(title).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func garminLastYearLine(_ values: GarminLastYearValues) -> Text {
        typealias G = GarminComparisonConstants
        var text = Text(G.lastYearTitle + ": ").foregroundStyle(BrandColors.dim)
        if let loop = values.loop {
            text = text + Text(G.loopName + " ").foregroundStyle(BrandColors.dim) + Text(loop).foregroundStyle(BrandColors.accent)
        }
        if let garmin = values.garmin {
            if values.loop != nil { text = text + Text(G.separator).foregroundStyle(BrandColors.dim) }
            text = text + Text(G.name + " ").foregroundStyle(BrandColors.dim) + Text(garmin).foregroundStyle(BrandColors.garmin)
        }
        return text
    }

    private var monthlyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart(model.monthly) { month in
                BarMark(x: .value("Mês", month.date, unit: .month), y: .value("Média", month.value))
                    .foregroundStyle(BrandColors.fitness.opacity(0.8))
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
        .brandCard()
    }
}
