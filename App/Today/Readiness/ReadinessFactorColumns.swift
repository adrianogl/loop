import SwiftUI

struct ReadinessFactorColumns: View {
    let rows: [ReadinessFactorRowData]
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = ReadinessFactorColumnsConstants

    var body: some View {
        if typeSize.isAccessibilitySize {
            ReadinessFactorLanes(rows: rows)
        } else {
            VStack(spacing: 0) {
                line
                ProportionalHStack(weights: rows.map { C.weights[$0.component] ?? 1 }, spacing: 0) {
                    ForEach(rows) { row in
                        column(row, first: row.id == rows.first?.id)
                    }
                }
                line
            }
        }
    }

    private var line: some View {
        Rectangle().fill(BrandColors.line).frame(height: 1)
    }

    private func column(_ row: ReadinessFactorRowData, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: C.labelSpacing) {
            Text(C.names[row.component] ?? row.name)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
            value(row).frame(minHeight: C.valueHeight, alignment: .leading)
        }
        .padding(.vertical, DSSpacing.s3)
        .padding(.leading, first ? 0 : DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .overlay(alignment: .leading) {
            if !first { Rectangle().fill(BrandColors.line).frame(width: 1) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func value(_ row: ReadinessFactorRowData) -> some View {
        if let points = row.points {
            ReadinessFactorArrowValue(points: points, size: C.valueSize, arrowSize: C.arrowSize)
        } else if row.group == .missing, row.pointsText == nil || row.pointsText == TodayConstants.factorNotRecorded {
            Text(C.missing)
                .font(BrandFonts.number(C.valueSize))
                .foregroundStyle(BrandColors.dim)
                .accessibilityLabel(TodayConstants.factorNoData)
        } else if row.group == .baseline, let text = row.pointsText {
            Text(text).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.text)
        } else {
            Text(row.valueText)
                .font(.footnote)
                .foregroundStyle(row.pointsText == TodayConstants.factorPending ? BrandColors.attentionText : BrandColors.dim)
                .lineLimit(2)
                .minimumScaleFactor(DSStatConstants.minimumScale)
        }
    }
}
