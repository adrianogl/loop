import SwiftUI
import WorkoutAnalysis

struct CourseTargetsCard: View {
    let review: CourseReview
    @State private var expanded = false

    private var laps: [(lap: Int, rows: [CourseReviewRow])] {
        Dictionary(grouping: review.rows, by: \.target.lap).sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
            Text(CourseReviewText.summary(review))
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            let groups = laps
            let titles = CourseReviewText.legTitles(review.rows.map(\.target))
            ForEach(Array(groups.enumerated()), id: \.element.lap) { index, group in
                if index == 0 || expanded {
                    lap(titles[group.lap] ?? "", rows: group.rows)
                }
            }
            if groups.count > 1, !expanded, let next = groups.dropFirst().first {
                Button { withAnimation { expanded = true } } label: {
                    DSLaneLink(title: CourseReviewText.show(titles[next.lap] ?? ""))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lap(_ title: String, rows: [CourseReviewRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                DSSectionTitle(title)
                Spacer(minLength: 8)
                Text(CourseReviewText.header).font(.caption2).foregroundStyle(BrandColors.dim)
            }
            .padding(.bottom, 4)
            ForEach(rows, id: \.position) { row in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: CourseConstants.reviewSwatchCorner, style: .continuous)
                        .fill(CourseConstants.color(for: row.target.terrain))
                        .frame(width: CourseConstants.reviewSwatchSize, height: CourseConstants.reviewSwatchSize)
                        .accessibilityHidden(true)
                    Text(CourseReviewText.rowTitle(row.target)).font(.subheadline).foregroundStyle(BrandColors.text)
                    Spacer(minLength: 6)
                    Text(CourseReviewText.range(row.fastest, row.slowest)).font(.footnote).foregroundStyle(BrandColors.dim)
                    Text(CourseReviewText.pace(row.pace)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        .frame(minWidth: CourseConstants.reviewPaceWidth, alignment: .trailing)
                    Text(CourseReviewText.mark(row.status) ?? "")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(row.status == .inTarget ? BrandColors.ready : BrandColors.attentionText)
                        .frame(width: CourseConstants.reviewMarkWidth)
                }
                .monospacedDigit()
                .padding(.vertical, DSLaneConstants.verticalPadding)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
        }
    }
}
