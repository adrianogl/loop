import SwiftUI

struct PlanComparisonCard: View {
    let rows: [BriefingComparison]
    let note: String?
    var title = PlannedViewConstants.comparison
    var showsLabel = true

    private typealias C = PlannedViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DSLaneGroup(title: showsLabel ? scoreTitle : nil) {
                if !showsLabel {
                    DSLane(title: scoreTitle, dimmed: true)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    DSLane(title: row.label, detail: String(format: C.comparePlannedFormat, row.planned)) {
                        HStack(spacing: DSSpacing.s2) {
                            DSLaneValue(text: row.done)
                            Text(row.ok ? C.compareOkMark : C.compareOffMark)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(row.ok ? BrandColors.accent : BrandColors.attentionText)
                        }
                    }
                }
            }
            if let note {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim)
                    .padding(.top, DSSpacing.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scoreTitle: String {
        title + C.compareSeparator + String(format: C.compareScoreFormat, rows.filter(\.ok).count, rows.count)
    }
}
