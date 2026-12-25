import Insights
import SwiftUI

struct ProfileYearSection: View {
    let year: Int
    let totals: YearTotals
    let sets: ProfileYearSets

    private typealias C = ProfileYearConstants

    var body: some View {
        if totals.runs > 0 || !totals.strengthDays.isEmpty {
            DSLaneGroup(title: String(year), hidesBottomLine: true) {
                if totals.runs > 0 {
                    row(C.run, isStrength: false, columns: ProfileYearText.run(totals))
                }
                if !totals.strengthDays.isEmpty {
                    row(C.strength, isStrength: true, columns: ProfileYearText.strength(totals, sets: sets))
                }
            }
        }
    }

    private func row(_ title: String, isStrength: Bool, columns: [ProfileYearColumn]) -> some View {
        HStack(alignment: .center, spacing: DSSpacing.s2) {
            HStack(spacing: C.markSpacing) {
                WorkoutKindMark(isStrength: isStrength).frame(width: C.markWidth)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isStrength ? BrandColors.strength : BrandColors.fitness)
                    .lineLimit(1)
                    .minimumScaleFactor(C.numberScale)
            }
            .frame(width: C.titleWidth, alignment: .leading)
            ForEach(columns) { column in
                VStack(alignment: .leading, spacing: 0) {
                    Text(column.value).font(BrandFonts.number(C.numberSize)).foregroundStyle(BrandColors.text)
                    Text(column.label).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .lineLimit(1)
                .minimumScaleFactor(C.numberScale)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(columns.count..<max(C.columnCount, columns.count), id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
        .padding(.vertical, C.rowPadding)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ProfileYearText.spoken(title, columns))
    }
}
