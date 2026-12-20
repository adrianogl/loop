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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(bigText).font(BrandFonts.number(30)).foregroundStyle(BrandColors.text)
                Spacer()
                if let percent = report.percent {
                    Text(String(format: C.percentFormat, percent))
                        .font(BrandFonts.number(22))
                        .foregroundStyle(BrandColors.text)
                }
            }
            WeeklyDaysRow(days: report.days, compact: sizeClass != .regular, strength: strength, neutral: true)
            ForEach(warnings, id: \.self) { warning in
                Text(String(format: C.warningFormat, warning))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            NavigationLink(value: TodayRoute.week) { CardLinkFooter(title: TodayText.volumeLink(series) ?? CardLinkConstants.week) }
                .buttonStyle(.cardLink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var bigText: AttributedString {
        let done = TodayText.decimal(report.doneKm, fractionDigits: 1)
        let state = String(format: C.stateTailFormat, isClosed ? C.closedState : C.openState)
        var text = AttributedString(report.plannedKm == nil ? String(format: C.bigNoPlanFormat, done) : done)
        var tail = AttributedString(report.plannedKm.map { String(format: C.bigTailFormat, TodayText.decimal($0, fractionDigits: 1)) + state } ?? state)
        tail.font = BrandFonts.number(15)
        tail.foregroundColor = BrandColors.dim
        text.append(tail)
        return text
    }
}
