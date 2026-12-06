import Insights
import SwiftUI

struct ChallengeCard: View {
    let challenge: PhaseChallenge

    var body: some View {
        NavigationLink(value: TodayRoute.challenge) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                HStack {
                    DSCardLabel(GamificationText.challengeLabel(challenge))
                    Spacer(minLength: 0)
                    CardLinkChevron()
                }
                Text(GamificationText.challengeGoal(challenge))
                    .font(.headline)
                    .foregroundStyle(BrandColors.text)
                    .multilineTextAlignment(.leading)
                ChallengeTicks(challenge: challenge)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        }
        .buttonStyle(.cardLink)
    }
}
