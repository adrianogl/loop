import Insights
import LoopCore
import SwiftUI

struct TodayWeekCard: View {
    let report: WeeklyReport
    let today: Day
    var challenge: PhaseChallenge?
    var strength: [Day: String] = [:]
    var warnings: [String] = []

    private typealias C = TodayConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            header
            NavigationLink(value: TodayRoute.week) {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    WeekKilometers(done: report.doneKm, planned: report.plannedKm)
                    DSWeekBars(bars: TodayWeekBars.make(report.days, strength: strength, today: today), doneColor: BrandColors.fitness)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
            ForEach(warnings, id: \.self) { warning in
                Text(String(format: WeeklyReportConstants.warningFormat, warning))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var header: some View {
        if let challenge {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                DSSectionTitle(C.weekTitle)
                NavigationLink(value: TodayRoute.challenge) {
                    DSSectionTrailing(text: TodayWeekBars.challenge(challenge), showsChevron: true)
                        .padding(.vertical, C.weekLinkInset)
                        .padding(.leading, C.weekLinkInset)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cardLink)
                .accessibilityLabel(GamificationText.challengeGoal(challenge))
                .accessibilityValue(GamificationText.compactLine(challenge))
                .padding(.vertical, -C.weekLinkInset)
            }
        } else {
            NavigationLink(value: TodayRoute.week) { DSSectionHeader(title: C.weekTitle, showsChevron: true) }
                .buttonStyle(.cardLink)
        }
    }
}
