import Insights
import LoopCore
import Observation
import SwiftData

@MainActor @Observable final class SameEffortDetailModel {
    let today: Day
    let planStart: Day?
    @ObservationIgnored private let container: ModelContainer
    private(set) var period: MetricPeriod
    private(set) var report: SameEffortReport?
    private(set) var isLoading = false

    init(period: MetricPeriod, planStart: Day?, container: ModelContainer, today: Day, report: SameEffortReport? = nil) {
        self.period = MetricPeriodOption.available(period, planStart: planStart)
        self.planStart = planStart
        self.container = container
        self.today = today
        self.report = report
    }

    func select(period newPeriod: MetricPeriod) async {
        guard newPeriod != period else { return }
        period = newPeriod
        await load()
    }

    func load() async {
        isLoading = true
        let requested = period
        let (container, today, planStart) = (container, today, planStart)
        let loaded = await Task.detached(priority: .userInitiated) {
            (try? sameEffortReport(context: ModelContext(container), today: today, period: requested, planStart: planStart)) ?? .empty
        }.value
        guard !Task.isCancelled, requested == period else { return }
        report = loaded
        isLoading = false
    }
}
