import SwiftUI
import LoopCore
import WorkoutAnalysis

struct LastRunCompactCard: View {
    let lastRun: LastRunSummary
    let today: Day
    var plannedKm: Double?

    private typealias L = LastRunConstants

    var body: some View {
        NavigationLink(value: TodayRoute.lastRun) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionHeader(title: TodayConstants.lastRunTitle, trailing: LastRunBuilder.relativeDay(lastRun, today: today), showsChevron: true)
                if (lastRun.score ?? 0) >= ScoreConstants.perfectScore {
                    summary
                        .brandCard()
                        .perfectScoreCard(score: lastRun.score, activityId: lastRun.activityId)
                } else {
                    summary
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
    }

    private var summary: some View {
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
                Text(LastRunBuilder.compactTitle(lastRun))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                Text(lastRun.reading ?? lastRun.evolution ?? LastRunBuilder.compactLine(lastRun, plannedKm: plannedKm))
                    .font(.subheadline)
                    .foregroundStyle(lastRun.heartRateHigh == true ? BrandColors.attentionText : BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
