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
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    (Text("\(T.challengeDoneCount(challenge))").font(BrandFonts.number(C.scoreSize)).foregroundStyle(BrandColors.text)
                        + Text(T.challengeScoreSeparator + "\(challenge.ticks.count)").font(BrandFonts.number(C.scoreTotalSize)).foregroundStyle(BrandColors.dim))
                    Text(T.challengeScoreNote(challenge))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(T.challengeDoneCount(challenge) == challenge.ticks.count ? BrandColors.ready : BrandColors.dim)
                }
                DSAnswerHeadline(primary: T.challengeGoal(challenge), level: .subpage)
                DSLaneGroup(title: weekLabel) {
                    ChallengeTickLanes(challenge: challenge)
                }
                Text(T.challengeRule(challenge.kind)).font(.footnote).foregroundStyle(BrandColors.dim)
                    .padding(.top, DSSpacing.s2)
                DSSectionTitle(T.whyLabel)
                    .padding(.top, DSLaneConstants.groupTop)
                    .padding(.bottom, DSLaneConstants.groupLabelBottom)
                Text(T.challengeWhy(challenge)).font(.subheadline).foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let allLinkTally { allLink(allLinkTally).padding(.top, DSLaneConstants.groupTop) }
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
            DSLaneGroup {
                DSLaneLink(title: T.challengesSeeAllLong, trailing: T.tally(tally))
            }
        }
        .buttonStyle(.cardLink)
    }
}
