import SwiftUI
import WorkoutAnalysis

struct LastRunCompactCard: View {
    let lastRun: LastRunSummary
    var plannedKm: Double?

    private typealias L = LastRunConstants

    var body: some View {
        NavigationLink(value: TodayRoute.lastRun) {
            HStack(alignment: .center, spacing: DSSpacing.s4) {
                if lastRun.scorePending {
                    ScoreLoadingBadge()
                } else if let score = lastRun.score {
                    Text("\(score)")
                        .font(BrandFonts.number(L.compactScoreSize))
                        .foregroundStyle(ScoreBadge.textColor(for: score))
                        .accessibilityLabel("\(ScoreConstants.badgeCaption) \(score)")
                } else if lastRun.isFreeRun == true {
                    DSChip(text: FreeRunConstants.chip)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(LastRunBuilder.compactTitle(lastRun) + L.compactDateSeparator + lastRun.dateText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .lineLimit(1)
                    Text(lastRun.reading ?? lastRun.evolution ?? LastRunBuilder.compactLine(lastRun, plannedKm: plannedKm))
                        .font(.footnote)
                        .foregroundStyle(lastRun.heartRateHigh == true ? BrandColors.attentionText : BrandColors.dim)
                        .lineLimit(L.compactReadingLines)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                CardLinkChevron()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
            .perfectScoreCard(score: lastRun.score, activityId: lastRun.activityId)
        }
        .buttonStyle(.cardLink)
    }
}
