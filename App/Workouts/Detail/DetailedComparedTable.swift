import SwiftUI

struct DetailedComparedTable: View {
    let rows: [DetailedComparedRow]
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = DetailedScreenConstants

    var body: some View {
        if typeSize.isAccessibilitySize { stacked } else { grid }
    }

    private var hasHeartRate: Bool { rows.contains { $0.heartRate != nil } }

    private var grid: some View {
        Grid(alignment: .topTrailing, horizontalSpacing: DSSpacing.s4, verticalSpacing: 0) {
            GridRow {
                caption(C.comparedRunTitle).frame(maxWidth: .infinity, alignment: .leading)
                caption(C.comparedPaceTitle)
                if hasHeartRate { caption(C.comparedHeartRateTitle) }
            }
            .padding(.bottom, DSSpacing.s1)
            .accessibilityHidden(true)
            rule
            ForEach(rows) { row in
                GridRow(alignment: .firstTextBaseline) {
                    title(row).frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.pace).monospacedDigit().fixedSize()
                    if hasHeartRate { Text(row.heartRate ?? PlanDoneConstants.missing).monospacedDigit().fixedSize() }
                }
                .font(.subheadline.weight(row.isCurrent ? .bold : .regular))
                .foregroundStyle(BrandColors.text)
                .padding(.vertical, C.comparedRowPadding)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(DetailedScreenText.spoken(row))
                rule
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    title(row)
                    Text(DetailedScreenText.numbers(row)).monospacedDigit()
                }
                .font(.subheadline.weight(row.isCurrent ? .bold : .regular))
                .foregroundStyle(BrandColors.text)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(DetailedScreenText.spoken(row))
                rule
            }
        }
    }

    private var rule: some View { Rectangle().fill(BrandColors.line).frame(height: 1) }

    private func title(_ row: DetailedComparedRow) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(row.title).fixedSize(horizontal: false, vertical: true)
            if row.isOtherFormat { caption(C.otherFormat) }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
