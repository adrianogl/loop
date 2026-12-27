import Insights
import SwiftUI

struct EvolutionAchievementsSection: View {
    let board: PlanBadgeBoard?
    let history: HistoryBadgeBoard?
    let challenge: PhaseChallenge?

    private typealias C = EvolutionSummaryConstants
    private typealias G = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            VStack(alignment: .leading, spacing: 0) {
                EvolutionSectionLink(title: C.achievements, route: .achievements)
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(T.boardScore(plan: board, history: history?.board))
                        .font(BrandFonts.number(C.tileValueSize))
                        .foregroundStyle(BrandColors.text)
                    Text(T.boardCaption(plan: board)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                .accessibilityElement(children: .combine)
            }
            if next != nil || challenge != nil {
                LazyVGrid(columns: columns(G.summaryCardColumn), spacing: G.badgeSpacing) {
                    if let next {
                        NavigationLink(value: EvolutionRoute.achievements) { NextBadgeCard(badge: next) }.buttonStyle(.cardLink)
                    }
                    if let challenge {
                        NavigationLink(value: EvolutionRoute.challenge) { WeekChallengeCard(challenge: challenge) }.buttonStyle(.cardLink)
                    }
                }
            }
            let earned = T.recentlyEarned(plan: board, history: history?.board)
            if !earned.isEmpty {
                LazyVGrid(columns: columns(G.summaryEarnedColumn), alignment: .leading, spacing: G.badgeSpacing) {
                    ForEach(earned) { badge in
                        BadgeWorkoutLink(badge: badge) { row(badge) }
                    }
                }
            }
        }
    }

    private var next: PlanBadge? { board?.next ?? history?.board.next }

    private func columns(_ minimum: CGFloat) -> [GridItem] {
        [GridItem(.adaptive(minimum: minimum), spacing: G.badgeSpacing, alignment: .topLeading)]
    }

    private func row(_ badge: PlanBadge) -> some View {
        HStack(spacing: DSSpacing.s3) {
            BadgeIcon(badge: badge, width: G.badgeSummaryWidth)
            VStack(alignment: .leading, spacing: 0) {
                Text(badge.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(T.badgeStatus(badge)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityValue(T.earnedValue)
    }
}
