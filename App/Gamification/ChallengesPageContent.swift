import Insights
import SwiftUI

struct ChallengesPageContent: View {
    let subtitle: String?
    let challenge: PhaseChallenge?
    let weeks: [PhaseChallengeWeek]
    let tally: PhaseChallengeTally

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                section(T.challengesThisWeek)
                thisWeek
                section(T.challengesPrevious)
                previous
                section(T.challengesKinds)
                Text(T.challengesKindsIntro)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .padding(.bottom, DSSpacing.s3)
                kinds
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationTitle(T.challengesTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if let subtitle {
                Text(subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if challenge == nil && tally.done + tally.missed == 0 {
                DSAnswerHeadline(primary: T.challengesNone, level: .subpage)
            } else {
                DSAnswerHeadline(primary: T.challengesHeadline(tally), secondary: T.challengesStreak(tally), level: .subpage)
            }
        }
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSLaneConstants.groupTop)
            .padding(.bottom, DSLaneConstants.groupLabelBottom)
    }

    @ViewBuilder
    private var thisWeek: some View {
        if let challenge {
            DSLaneGroup {
                NavigationLink {
                    ChallengeDetailView(challenge: challenge)
                } label: {
                    DSLane(
                        title: T.challengeGoal(challenge),
                        detail: T.compactLine(challenge),
                        value: "\(T.challengeDoneCount(challenge))" + T.challengeScoreSeparator + "\(challenge.ticks.count)",
                        showsChevron: true
                    )
                }
                .buttonStyle(.cardLink)
            }
        } else {
            DSLaneGroup {
                DSLane(title: T.challengesNone, dimmed: true)
            }
        }
    }

    @ViewBuilder
    private var previous: some View {
        let closed = Array(PhaseChallengeHistory.closed(weeks).reversed())
        if closed.isEmpty {
            Text(T.challengesHistoryEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            DSLaneGroup {
                ForEach(closed) { week in row(week) }
            }
        }
    }

    private func row(_ week: PhaseChallengeWeek) -> some View {
        let tone: DSStateTone = week.isDone ? .good : .bad
        return NavigationLink {
            ChallengeDetailView(challenge: week.challenge, weekLabel: TrainerText.weekTitle(index: week.weekIndex, start: week.weekStart))
        } label: {
            DSLane(title: T.challengeShortGoal(week), detail: T.challengeWeekLine(week), showsChevron: true) {
                Text(tone.mark + DSStateBadgeConstants.separator + (week.isDone ? T.challengeDone : T.challengeMissed).lowercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(week.isDone ? BrandColors.ready : BrandColors.danger)
            }
        }
        .buttonStyle(.cardLink)
    }

    private var kinds: some View {
        DSLaneGroup {
            ForEach(PhaseChallengeKind.allCases, id: \.self) { kind in
                DSLane(title: T.challengeName(kind), detail: T.challengeSummary(kind))
            }
        }
    }
}
