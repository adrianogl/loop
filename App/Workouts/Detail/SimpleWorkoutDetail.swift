import SwiftUI

struct SimpleWorkoutDetail: View {
    let summary: WorkoutSummary
    let zoneShares: [ZoneShare]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            SummaryHeadline(title: summary.title)
            SummaryHeader(summary: summary)
            if !zoneShares.isEmpty {
                DSSectionTitle(WorkoutDetailConstants.sectionZones).id(WorkoutDetailSection.zones)
                ZonesBar(shares: zoneShares)
            }
        }
    }
}
