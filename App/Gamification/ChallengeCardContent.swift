import Insights
import SwiftUI

struct ChallengeCardContent<Footer: View>: View {
    let challenge: PhaseChallenge
    let label: String
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack {
                DSCardLabel(label)
                Spacer(minLength: 0)
                CardLinkChevron()
            }
            Text(GamificationText.challengeGoal(challenge))
                .font(.headline)
                .foregroundStyle(BrandColors.text)
                .multilineTextAlignment(.leading)
            ChallengeTicks(challenge: challenge)
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

extension ChallengeCardContent where Footer == EmptyView {
    init(challenge: PhaseChallenge, label: String) {
        self.init(challenge: challenge, label: label) { EmptyView() }
    }
}
