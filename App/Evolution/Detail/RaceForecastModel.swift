import Foundation
import Insights
import LoopCore
import Observation
import Storage
import SwiftData

@MainActor @Observable final class RaceForecastModel {
    let meters: Double
    let today: Day
    let planStart: Day?
    private(set) var period: MetricPeriod
    private(set) var loadedPeriod: MetricPeriod
    private(set) var chart: ForecastChartData?
    private(set) var change: Double?
    private(set) var isLoading = false
    private(set) var isLoaded = false
    @ObservationIgnored private let container: ModelContainer

    init(meters: Double, period: MetricPeriod, planStart: Day?, container: ModelContainer, today: Day) {
        self.meters = meters
        let available = MetricPeriodOption.available(period, planStart: planStart)
        self.period = available
        loadedPeriod = available
        self.planStart = planStart
        self.container = container
        self.today = today
    }

    var label: String { EvolutionDistances.label(meters: meters) }

    func select(period newPeriod: MetricPeriod) async {
        guard newPeriod != period else { return }
        period = newPeriod
        await load()
    }

    func load() async {
        isLoading = true
        let (container, today, planStart, meters, label, requested) = (container, today, planStart, meters, label, period)
        let result = await Task.detached(priority: .userInitiated) {
            Self.compute(container: container, today: today, planStart: planStart, meters: meters, label: label, period: requested)
        }.value
        guard !Task.isCancelled, requested == period else { return }
        loadedPeriod = requested
        chart = result?.chart
        change = result?.change
        isLoaded = true
        isLoading = false
    }

    nonisolated private static func compute(
        container: ModelContainer, today: Day, planStart: Day?, meters: Double, label: String, period: MetricPeriod
    ) -> RaceForecastLoad? {
        let context = ModelContext(container)
        guard meters > 0,
              let efforts = try? raceEfforts(context: context, today: today),
              let prediction = raceOutlook(distance: meters, goalSeconds: nil, efforts: efforts, today: today).today,
              let history = try? racePredictionHistory(distance: meters, context: context, today: today, period: period, planStart: planStart)
        else { return nil }
        return RaceForecastLoad(
            chart: ForecastChartData.make(
                label: label, today: prediction, history: history.points, events: history.events, raceDays: EvolutionModel.raceMarkers(context: context).map(\.day)
            ),
            change: history.points.first.map { prediction - $0.1 }
        )
    }
}
