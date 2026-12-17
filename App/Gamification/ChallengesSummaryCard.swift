import Insights
import SwiftUI

struct ChallengesSummaryCard: View {
    let challenge: PhaseChallenge?
    let tally: PhaseChallengeTally

    private typealias T = GamificationText

    var body: some View {
        NavigationLink {
            ChallengesPage()
        } label: {
            if let challenge {
                ChallengeCardContent(challenge: challenge, label: T.thisWeekChallengeLabel(challenge)) { footer }
            } else {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    HStack {
                        DSCardLabel(T.challengesThisWeek)
                        Spacer(minLength: 0)
                        CardLinkChevron()
                    }
                    Text(T.challengesNone).font(.subheadline).foregroundStyle(BrandColors.dim)
                    footer
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
            }
        }
        .buttonStyle(.cardLink)
    }

    private var footer: some View {
        VStack(spacing: DSSpacing.s2) {
            Rectangle().fill(BrandColors.line).frame(height: 1)
            HStack {
                Text(T.tally(tally)).font(.subheadline).foregroundStyle(BrandColors.dim)
                Spacer(minLength: DSSpacing.s2)
                Text(T.challengesSeeAll).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
        }
    }
}
