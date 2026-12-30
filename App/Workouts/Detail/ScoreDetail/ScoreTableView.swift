import SwiftUI

struct ScoreTableView: View {
    let table: ScoreTable

    private typealias C = ScoreDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Grid(alignment: .trailing, horizontalSpacing: DSSpacing.s2, verticalSpacing: 0) {
                GridRow(alignment: .bottom) {
                    ForEach(Array(table.columns.enumerated()), id: \.offset) { index, column in
                        cell(column, index: index).foregroundStyle(BrandColors.dim)
                    }
                }
                .font(.footnote)
                .accessibilityHidden(true)
                ForEach(table.rows) { row in
                    Rectangle().fill(BrandColors.line).frame(height: 1).gridCellUnsizedAxes(.horizontal)
                    GridRow(alignment: .firstTextBaseline) {
                        cell(row.name, index: 0).fontWeight(row.isCurrent ? .semibold : .regular)
                        ForEach(Array(row.values.enumerated()), id: \.offset) { index, value in
                            self.value(value, isLast: index == row.values.count - 1, row: row)
                        }
                    }
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(BrandColors.text)
                    .padding(.vertical, C.tableRowPadding)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibility(row))
                }
            }
            if let note = table.note {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cell(_ text: String, index: Int) -> some View {
        Text(text)
            .multilineTextAlignment(index == 0 ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: index == 0 ? .infinity : nil, alignment: index == 0 ? .leading : .trailing)
            .gridColumnAlignment(index == 0 ? .leading : .trailing)
    }

    private func value(_ text: String, isLast: Bool, row: ScoreTableRow) -> some View {
        HStack(spacing: DSSpacing.s1) {
            Text(text)
                .fontWeight(isLast || row.isCurrent ? .semibold : .regular)
                .foregroundStyle(isLast && row.isOnTarget == false ? BrandColors.attentionText : BrandColors.text)
            if isLast, row.isOnTarget == true { Text(DSLaneConstants.checkMark).foregroundStyle(BrandColors.ready).fontWeight(.semibold) }
        }
        .multilineTextAlignment(.trailing)
    }

    private func accessibility(_ row: ScoreTableRow) -> String {
        let values = zip(table.columns.dropFirst(), row.values).map { $0 + C.columnSeparator + $1 }
        return ([row.name] + values + (row.isOnTarget == true ? [C.onTargetAccessibility] : [])).joined(separator: ", ")
    }
}
