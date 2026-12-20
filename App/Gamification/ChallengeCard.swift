import Insights
import SwiftUI

struct ChallengeCard: View {
    let challenge: PhaseChallenge

    var body: some View {
        NavigationLink(value: TodayRoute.challenge) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(GamificationText.challengeGoal(challenge))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    CardLinkChevron()
                }
                Text(GamificationText.compactLine(challenge))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
        }
        .buttonStyle(.cardLink)
    }
}
