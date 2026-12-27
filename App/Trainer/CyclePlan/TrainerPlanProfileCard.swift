import Insights
import SwiftUI

struct TrainerPlanProfileCard: View {
    let profile: TrainerPlanProfile
    let focus: TrainerFocus?

    private typealias T = TrainerPlanProfileText
    private typealias C = TrainerPlanProfileCardConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(T.section)
            Text(T.name(profile.character)).font(.title2.weight(.bold)).foregroundStyle(BrandColors.text)
            Text(T.description(profile.character))
                .font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                grid(columns: 2).frame(minWidth: C.twoColumnsWidth)
                grid(columns: 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func grid(columns: Int) -> some View {
        let rows = T.rows(profile, focus: focus)
        return Grid(alignment: .topLeading, horizontalSpacing: C.columnSpacing, verticalSpacing: 0) {
            ForEach(Array(stride(from: 0, to: rows.count, by: columns)), id: \.self) { start in
                GridRow { ForEach(rows[start..<min(start + columns, rows.count)], content: row) }
            }
        }
    }

    private func row(_ row: TrainerPlanProfileRow) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) {
            HStack {
                Text(row.title)
                Spacer()
                Text(row.word).fontWeight(.semibold)
            }
            .font(.subheadline).foregroundStyle(BrandColors.text)
            HStack(spacing: C.barSpacing) {
                ForEach(1...row.levels, id: \.self) { index in
                    Capsule().fill(index <= row.level ? BrandColors.accentFill : BrandColors.track).frame(height: C.barHeight)
                }
            }
            Text(row.detail).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
