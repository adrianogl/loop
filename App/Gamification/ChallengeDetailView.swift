import Insights
import SwiftUI

struct ChallengeDetailView: View {
    let challenge: PhaseChallenge

    private typealias T = GamificationText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
                Text(T.challengeGoal(challenge))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(BrandColors.text)
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.whyLabel).font(.footnote).foregroundStyle(BrandColors.dim)
                    Text(T.challengeWhy(challenge)).font(.body).foregroundStyle(BrandColors.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    DSCardLabel(T.thisWeekLabel)
                    ChallengeTicks(challenge: challenge)
                    Text(T.challengeRule(challenge.kind)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationTitle(T.challengeTitle(challenge.phase))
        .navigationBarTitleDisplayMode(.inline)
    }
}
