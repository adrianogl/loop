import Insights
import LoopCore
import SwiftUI

struct MetricPeriodBar: View {
    let period: MetricPeriod
    let planStart: Day?
    let onSelect: (MetricPeriod) -> Void

    var body: some View {
        DSSegmentBar(
            options: MetricPeriodOption.options(planStart: planStart).map { DSSegmentOption(value: $0.period, title: $0.title) },
            selection: Binding(get: { period }, set: onSelect)
        )
    }
}
