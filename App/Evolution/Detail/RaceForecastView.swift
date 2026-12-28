import Insights
import SwiftUI

struct RaceForecastView: View {
    @State private var model: RaceForecastModel
    let reference: ForecastReference

    init(model: RaceForecastModel, reference: ForecastReference) {
        _model = State(initialValue: model)
        self.reference = reference
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ForecastDetailHeader(
                    isRace: reference.isRace,
                    caption: reference.caption ?? ForecastDetailConstants.missingRace,
                    value: model.chart.map { WorkoutListModel.clockText($0.today) } ?? DSTrackOvalConstants.placeholder,
                    sentence: model.isLoaded ? ForecastDetailText.sentence(today: model.chart?.today, change: model.change, period: model.loadedPeriod) : nil
                )
                MetricPeriodBar(period: model.period, planStart: model.planStart) { period in Task { await model.select(period: period) } }
                if !model.isLoaded {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.top, MetricDetailConstants.loaderTop)
                } else if let chart = model.chart {
                    EvolutionForecastChart(data: chart, reference: reference)
                        .id(model.period)
                        .opacity(model.isLoading ? MetricDetailConstants.loadingOpacity : 1)
                    DSExplanationText(items: ExplanationConstants.forecast)
                    DSLaneGroup(title: MetricDetailConstants.periodTitle, first: true) {
                        ForecastLanes(lanes: ForecastDetailText.lanes(today: chart.today, change: model.change, reference: reference, tracksRecord: false))
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(String(format: ForecastDetailConstants.raceTitleFormat, model.label))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }
}
