import Insights
import SwiftUI

struct ChallengeDetailView: View {
    let challenge: PhaseChallenge
    var weekLabel = GamificationText.thisWeekLabel
    var allLinkTally: PhaseChallengeTally?

    private typealias C = GamificationConstants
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
                    DSCardLabel(weekLabel)
                    ChallengeTicks(challenge: challenge)
                    Text(T.challengeRule(challenge.kind)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
                if let allLinkTally { allLink(allLinkTally) }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationTitle(T.challengeTitle(challenge.phase))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func allLink(_ tally: PhaseChallengeTally) -> some View {
        NavigationLink {
            ChallengesPage()
        } label: {
            HStack(spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(T.challengesSeeAllLong).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(T.tally(tally)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Spacer(minLength: DSSpacing.s2)
                CardLinkChevron()
            }
            .brandCard()
            .overlay(
                RoundedRectangle(cornerRadius: DSRadius.card, style: .continuous)
                    .strokeBorder(BrandColors.accent.opacity(C.challengeAllLinkBorderOpacity), lineWidth: 1)
            )
        }
        .buttonStyle(.cardLink)
    }
}
