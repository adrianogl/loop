import Insights
import SwiftUI

struct ChallengeCard: View {
    let challenge: PhaseChallenge

    var body: some View {
        NavigationLink(value: TodayRoute.challenge) {
            ChallengeCardContent(challenge: challenge, label: GamificationText.challengeLabel(challenge))
        }
        .buttonStyle(.cardLink)
    }
}
