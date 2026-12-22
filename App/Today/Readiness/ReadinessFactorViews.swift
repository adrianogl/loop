import SwiftUI

enum ReadinessFactorScale {
    static func valueColor(_ points: Double?) -> Color {
        guard let points else { return BrandColors.dim }
        return points >= 0 ? BrandColors.ready : BrandColors.attentionText
    }
}

struct ReadinessFactorArrowValue: View {
    let points: Double
    var size: Double = 15
    var arrowSize: Double = TodayConstants.driverArrowSize

    private typealias C = TodayConstants

    var body: some View {
        HStack(spacing: DSSpacing.s1) {
            Image(systemName: points >= 0 ? C.driverUpSymbol : C.driverDownSymbol)
                .font(.system(size: arrowSize, weight: .semibold))
                .accessibilityLabel(points >= 0 ? C.driverUp : C.driverDown)
            Text(TodayText.decimal(abs(points), fractionDigits: 1))
                .font(BrandFonts.number(size))
        }
        .foregroundStyle(ReadinessFactorScale.valueColor(points))
    }
}

struct ReadinessFactorLanes: View {
    let rows: [ReadinessFactorRowData]
    var showsDetail = false

    var body: some View {
        ForEach(rows) { row in
            DSLane(title: row.name, detail: showsDetail ? row.detail : nil) {
                ReadinessFactorLaneValue(row: row)
            }
        }
    }
}

struct ReadinessFactorLaneValue: View {
    let row: ReadinessFactorRowData

    var body: some View {
        if let points = row.points {
            ReadinessFactorArrowValue(points: points, size: DSLaneConstants.valueSize)
        } else {
            Text(row.valueText)
                .font(.subheadline)
                .foregroundStyle(row.pointsText == TodayConstants.factorPending ? BrandColors.attentionText : BrandColors.dim)
        }
    }
}
