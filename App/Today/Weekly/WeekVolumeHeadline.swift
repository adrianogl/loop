import SwiftUI

struct WeekVolumeHeadline: View {
    let report: WeeklyReport
    var size = WeeklyReportConstants.bigNumberSize

    private typealias C = WeeklyReportConstants

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s3) {
            number
            Spacer(minLength: DSSpacing.s2)
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(WeeklyReportText.volumeCaption(report), id: \.self) { line in
                    Text(line).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var number: some View {
        let parts = WeeklyReportText.splitDecimal(report.doneKm)
        return (Text(parts.whole).font(BrandFonts.number(size)) + Text(parts.fraction).font(BrandFonts.number(size * C.bigFractionRatio)))
            .foregroundStyle(BrandColors.text)
    }
}
