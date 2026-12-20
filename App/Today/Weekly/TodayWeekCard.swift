import SwiftUI
import LoopCore

struct TodayWeekCard: View {
    let report: WeeklyReport
    let isClosed: Bool
    let series: VolumeSeries
    var strength: [Day: String] = [:]
    var warnings: [String] = []

    @Environment(\.horizontalSizeClass) private var sizeClass
    private typealias C = WeeklyReportConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            WeekVolumeHeadline(report: report)
            WeeklyDaysRow(days: report.days, compact: sizeClass != .regular, strength: strength, neutral: true)
            ForEach(warnings, id: \.self) { warning in
                Text(String(format: C.warningFormat, warning))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            DSLaneGroup {
                NavigationLink(value: TodayRoute.week) { DSLaneLink(title: C.weekLink, trailing: TodayText.volumeLink(series)) }
                    .buttonStyle(.cardLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
