import Insights
import SwiftUI

struct AchievementsSection: View {
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?
    let tally: PhaseChallengeTally

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        if let board {
            DSSectionTitle(T.blockLabel(board))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: C.badgeSpacing), count: C.badgeColumns), spacing: C.badgeSpacing) {
                ForEach(board.badges) { badge in
                    cell(badge)
                }
            }
            .brandCard()
            if let next = board.next, let progress = next.progress {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    DSCardLabel(T.nextLabel)
                    Text(next.title).font(.headline).foregroundStyle(BrandColors.text)
                    DSProgressBar(value: progress.share, height: C.progressHeight)
                    Text(T.nextDetail(next)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
            }
        } else {
            DSEmptyState(symbol: C.fallbackSymbol, title: T.emptyBoardTitle, text: T.emptyBoard)
                .brandCard()
        }
        DSSectionTitle(T.challengesTitle)
        ChallengesSummaryCard(challenge: challenge, tally: tally)
    }

    @ViewBuilder
    private func cell(_ badge: PlanBadge) -> some View {
        if let earned = badge.earned, let id = earned.activityId {
            NavigationLink {
                if badge.kind == .strength { StrengthActivityDetailView(activityId: id) } else { WorkoutDetailView(activityId: id) }
            } label: {
                label(badge)
            }
            .buttonStyle(.plain)
        } else {
            label(badge)
        }
    }

    private func label(_ badge: PlanBadge) -> some View {
        VStack(spacing: DSSpacing.s1) {
            BadgeIcon(kind: badge.kind, earned: badge.earned != nil)
            Text(badge.title)
                .font(.caption2)
                .foregroundStyle(badge.earned != nil ? BrandColors.neutralText : BrandColors.dim)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if let earned = badge.earned {
                Text(T.shortDate(earned.day)).font(.caption2).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
