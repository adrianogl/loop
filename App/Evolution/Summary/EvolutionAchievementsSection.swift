import Insights
import SwiftUI

struct EvolutionAchievementsSection: View {
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?

    private typealias C = EvolutionSummaryConstants
    private typealias T = EvolutionSummaryText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                EvolutionSectionLink(title: C.achievements, route: .achievements)
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(board.map(GamificationText.boardScore) ?? GamificationText.emptyBoardScore)
                        .font(BrandFonts.number(C.tileValueSize))
                        .foregroundStyle(BrandColors.text)
                    Text(T.achievementsCaption(challenge: challenge)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                .accessibilityElement(children: .combine)
            }
            if let board {
                HStack(spacing: DSSpacing.s2) {
                    ForEach(T.shownBadges(board)) { badge in
                        BadgeIcon(kind: badge.kind, earned: badge.earned != nil).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}
