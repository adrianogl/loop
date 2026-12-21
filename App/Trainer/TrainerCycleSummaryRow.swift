import Insights
import SwiftUI

struct TrainerCycleSummaryRow: View {
    let summary: TrainerCycleSummary

    var body: some View {
        DSLane(title: summary.title, detail: TrainerCycleText.summaryLine(summary))
    }
}
